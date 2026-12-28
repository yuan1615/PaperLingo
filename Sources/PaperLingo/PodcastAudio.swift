import AVFoundation
import Accelerate
import AudioToolbox
import Foundation
import PaperCore

enum PodcastAudio {
    static func download(_ url: URL, to destination: URL,
                         progress: @escaping @Sendable (Double) -> Void) async throws {
        guard PodcastResolver.isPublicMediaURL(url) else {
            throw AppError.message("播客音频需要公开的 HTTPS 地址。")
        }
        try Task.checkCancellation()
        let files = FileManager.default
        let folder = destination.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        let staged = folder.appendingPathComponent(destination.lastPathComponent)
        let (events, continuation) = AsyncThrowingStream<Double, Error>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let delegate = PodcastDownload(destination: staged, events: continuation)
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 1_800
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        progress(0)
        session.downloadTask(with: url).resume()
        for try await fraction in events { progress(fraction) }
        try Task.checkCancellation()
        let validated = try normalizedFile(staged)
        _ = try await duration(of: validated)
        try Task.checkCancellation()
        if files.fileExists(atPath: destination.path) {
            _ = try files.replaceItemAt(destination, withItemAt: validated)
        } else {
            try files.moveItem(at: validated, to: destination)
        }
        progress(1)
    }

    /// A publisher's redirect URL can end in .m4a even when the downloaded file is MP3.
    /// Only rename the staged copy, using the container rather than its audio codec.
    static func normalizedFile(_ file: URL) throws -> URL {
        guard file.isFileURL else { return file }
        let formats: [AudioFileTypeID: String] = [
            kAudioFileMP3Type: "mp3", kAudioFileM4AType: "m4a", kAudioFileMPEG4Type: "mp4",
            kAudioFileAAC_ADTSType: "aac", kAudioFileWAVEType: "wav"
        ]
        var handle: AudioFileID?
        // With a misleading suffix, some decoders require an explicit format hint.
        for hint in [0] + formats.keys {
            if AudioFileOpenURL(file as CFURL, .readPermission, hint, &handle) == noErr { break }
            handle = nil
        }
        guard let handle else { return file }
        defer { AudioFileClose(handle) }
        var type: AudioFileTypeID = 0
        var size = UInt32(MemoryLayout.size(ofValue: type))
        guard AudioFileGetProperty(handle, kAudioFilePropertyFileFormat, &size, &type) == noErr else { return file }
        guard let ext = formats[type], file.pathExtension.lowercased() != ext else { return file }
        let destination = file.deletingPathExtension().appendingPathExtension(ext)
        try FileManager.default.moveItem(at: file, to: destination)
        return destination
    }

    static func duration(of file: URL) async throws -> Double {
        try Task.checkCancellation()
        guard let input = try? AVAudioFile(forReading: file), input.length > 0,
              input.processingFormat.sampleRate > 0, input.processingFormat.sampleRate.isFinite else {
            throw AppError.message("下载的文件没有可读取的音频，请检查单集链接或重新下载。")
        }
        return Double(input.length) / input.processingFormat.sampleRate
    }

    static func speechBreaks(file: URL, targets: [Double]) async throws -> [Double] {
        try Task.checkCancellation()
        guard !targets.isEmpty else { return [] }
        let input = try AVAudioFile(forReading: file, commonFormat: .pcmFormatFloat32, interleaved: false)
        let rate = input.processingFormat.sampleRate
        let seconds = Double(input.length) / rate
        guard rate > 0, rate <= 384_000, input.length > 1,
              targets.allSatisfy({ $0.isFinite && $0 > 0 && $0 < seconds }) else {
            throw AppError.message("播客分段时间超出音频范围。")
        }
        return try targets.enumerated().map { index, target in
            try Task.checkCancellation()
            // Keep neighbouring searches disjoint so a shared pause cannot collapse two segments.
            let previous = index == 0 ? 0 : targets[index - 1]
            let next = index + 1 == targets.count ? seconds : targets[index + 1]
            let lower = max(target - 4, (previous + target) / 2)
            let upper = min(target + 4, (next + target) / 2)
            guard upper - lower >= 0.2 else { return target }
            let first = AVAudioFramePosition((lower * rate).rounded())
            let count = AVAudioFrameCount(((upper - lower) * rate).rounded())
            guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: count) else {
                return target
            }
            input.framePosition = first
            try input.read(into: buffer, frameCount: count)
            try Task.checkCancellation()
            return pause(in: buffer, startingAt: Double(first) / rate, near: target)
        }
    }

    private static func pause(in buffer: AVAudioPCMBuffer, startingAt start: Double, near target: Double) -> Double {
        let rate = buffer.format.sampleRate
        let window = max(1, Int(rate * 0.2))
        let hop = max(1, window / 4)
        guard let samples = buffer.floatChannelData, buffer.frameLength >= window else { return target }
        // Measure the loudest channel in each 200 ms window, including isolated speakers on stereo tracks.
        let offsets = stride(from: 0, through: Int(buffer.frameLength) - window, by: hop)
        let levels = offsets.map { offset -> Float in
            var level: Float = 0
            for channel in 0..<Int(buffer.format.channelCount) {
                var energy: Float = 0
                vDSP_measqv(samples[channel] + offset, 1, &energy, vDSP_Length(window))
                level = max(level, energy)
            }
            return level
        }
        // Require roughly 16 dB of contrast and a quiet absolute level. Prefer nearby pauses.
        let threshold = min(0.0003, (levels.max() ?? 0) * 0.025)
        guard threshold > 0 else { return target }
        var best = target
        var bestScore = Double.infinity
        for (offset, level) in zip(offsets, levels) where level <= threshold {
            let centre = start + Double(offset + window / 2) / rate
            let score = Double(level / threshold) + abs(centre - target) / 4
            if score < bestScore {
                best = centre
                bestScore = score
            }
        }
        return best
    }

    static func chunk(file: URL, start: Double, end: Double) async throws -> Data {
        try Task.checkCancellation()
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
        defer { try? FileManager.default.removeItem(at: output) }
        // Closing the writer finalizes the M4A header before reading the file, including on macOS 14.
        try encode(file: file, start: start, end: end, output: output)
        try Task.checkCancellation()
        let size = try output.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 0, size < 24_000_000 else {
            throw AppError.message("播客音频片段为空或过大，请缩短片段后重试。")
        }
        return try Data(contentsOf: output)
    }

    private static func encode(file: URL, start: Double, end: Double, output: URL) throws {
        let input = try AVAudioFile(forReading: file)
        let format = input.processingFormat
        let rate = format.sampleRate
        let seconds = Double(input.length) / rate
        guard seconds.isFinite, start.isFinite, end.isFinite, start >= 0, start < seconds, end > start,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_384) else {
            throw AppError.message("播客音频片段的起止时间无效。")
        }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: format.channelCount,
            AVSampleRateKey: rate, AVEncoderBitRateKey: format.channelCount == 1 ? 64_000 : 96_000
        ]
        let writer = try AVAudioFile(forWriting: output, settings: settings)
        let first = AVAudioFramePosition((start * rate).rounded())
        let last = AVAudioFramePosition((min(seconds, end) * rate).rounded())
        input.framePosition = first
        var remaining = last - first
        while remaining > 0 {
            try Task.checkCancellation()
            let count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(buffer.frameCapacity)))
            try input.read(into: buffer, frameCount: count)
            guard buffer.frameLength > 0 else { break }
            try writer.write(from: buffer)
            remaining -= AVAudioFramePosition(buffer.frameLength)
        }
        guard remaining < last - first, remaining < AVAudioFramePosition(rate * 0.2) else {
            throw AppError.message("播客音频片段不完整，请重新下载。")
        }
    }
}

private final class PodcastDownload: NSObject, URLSessionDownloadDelegate {
    private let limit: Int64 = 512 * 1024 * 1024
    private let destination: URL
    private let events: AsyncThrowingStream<Double, Error>.Continuation

    init(destination: URL, events: AsyncThrowingStream<Double, Error>.Continuation) {
        self.destination = destination
        self.events = events
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        guard let url = request.url, PodcastResolver.isPublicMediaURL(url) else {
            completionHandler(nil)
            return
        }
        completionHandler(URLRequest(url: url))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite expected: Int64) {
        if expected > limit || totalBytesWritten > limit {
            events.finish(throwing: AppError.message("单集音频超过 512 MB，已停止下载。"))
            downloadTask.cancel()
        } else if expected > 0 {
            // Publish progress in half-percent increments, regardless of the number of network packets.
            let step = max(1, expected / 200)
            if totalBytesWritten / step > (totalBytesWritten - bytesWritten) / step {
                events.yield(min(0.99, Double(totalBytesWritten) / Double(expected)))
            }
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard let response = downloadTask.response as? HTTPURLResponse else {
            events.finish(throwing: AppError.message("无法读取音频服务器的响应，请稍后重试。"))
            return
        }
        guard response.statusCode == 200 else {
            events.finish(throwing: AppError.message("音频服务器未返回完整单集（HTTP \(response.statusCode)），请稍后重试或先在 Apple 播客中下载这集。"))
            return
        }
        do {
            let size = try location.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= limit else { throw AppError.message("单集音频超过 512 MB，已停止下载。") }
            try FileManager.default.moveItem(at: location, to: destination)
        } catch {
            events.finish(throwing: error)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        events.finish(throwing: error)
    }
}
