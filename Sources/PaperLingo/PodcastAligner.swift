import Accelerate
import AudioToolbox
import AVFoundation
import Darwin
import Foundation
import os
import PaperCore

/// One local model per alignment job. Only JSON and mono PCM cross the pipes.
final class PodcastAligner: Sendable {
    private struct Worker: Sendable {
        let process: Process
        let input: FileHandle
        let output: FileHandle
    }

    private struct State {
        var request: UUID?
        var worker: Worker?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let io = DispatchQueue(label: "PaperLingo.PodcastAlignment", qos: .utility)
    private let python: URL
    private let script: URL
    private let model: URL

    init(python: URL, script: URL, model: URL) {
        self.python = python
        self.script = script
        self.model = model
    }

    deinit { stop() }
    func stop() { interrupt(nil) }

    private func interrupt(_ id: UUID?) {
        let process = state.withLock { state -> Process? in
            guard id == nil || state.request == id else { return nil }
            defer { state = State() }
            return state.worker?.process
        }
        // Do not queue cancellation behind a blocked read or write.
        guard let process, process.isRunning else { return }
        process.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
    }

    private func worker(for id: UUID) throws -> Worker {
        try state.withLock { state in
            guard state.request == id else { throw CancellationError() }
            if let worker = state.worker, worker.process.isRunning { return worker }
            let process = Process(), input = Pipe(), output = Pipe()
            process.executableURL = python
            process.arguments = ["-I", "-B", "-u", script.path, "--model", model.path]
            process.environment = [
                "PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory(), "TMPDIR": NSTemporaryDirectory(),
                "LANG": "en_US.UTF-8", "HF_HUB_OFFLINE": "1", "TRANSFORMERS_OFFLINE": "1",
                "PYTORCH_ENABLE_MPS_FALLBACK": "1"
            ]
            process.standardInput = input
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            // A Python startup error should throw EPIPE, never terminate the app.
            guard fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1) == 0 else {
                throw CocoaError(.fileWriteUnknown)
            }
            try process.run()
            let worker = Worker(process: process, input: input.fileHandleForWriting, output: output.fileHandleForReading)
            state.worker = worker
            return worker
        }
    }

    func align(file: URL, texts: [String], start: Double, end: Double) async throws -> [PodcastSentence] {
        try Task.checkCancellation()
        guard !texts.isEmpty else { return [] }
        let id = UUID()
        try state.withLock { state in
            guard state.request == nil else { throw AppError.message("正在对齐另一段音频。") }
            state.request = id
        }
        let timeout = DispatchWorkItem { [weak self] in self?.interrupt(id) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 180, execute: timeout)
        defer {
            timeout.cancel()
            state.withLock { if $0.request == id { $0.request = nil } }
        }
        do {
            let cues: [PodcastSentence] = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { reply in
                    io.async { [self] in
                        reply.resume(with: Result {
                            let worker = try worker(for: id)
                            try send(file, start: start, end: end, texts: texts, to: worker.input)
                            return try receive(from: worker.output, texts: texts, start: start, end: end)
                        })
                    }
                }
            } onCancel: { self.interrupt(id) }
            try Task.checkCancellation()
            guard state.withLock({ $0.request == id }) else { throw CancellationError() }
            return cues
        } catch {
            let interrupted = state.withLock { $0.request != id }
            interrupt(id)
            try Task.checkCancellation()
            throw AppError.message(interrupted ? "本机逐句对齐超时或已停止。" : "本机逐句对齐未完成，请稍后重试。")
        }
    }

    private func send(_ file: URL, start: Double, end: Double, texts: [String], to input: FileHandle) throws {
        // AVAudioFile.framePosition can raise an Objective-C exception when a
        // decoder cannot seek. The underlying ExtAudioFile APIs return errors.
        let invalid = CocoaError(.fileReadCorruptFile)
        var handle: ExtAudioFileRef?
        guard ExtAudioFileOpenURL(file as CFURL, &handle) == noErr, let audio = handle else { throw invalid }
        defer { ExtAudioFileDispose(audio) }
        var source = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue: source))
        guard ExtAudioFileGetProperty(audio, kExtAudioFileProperty_FileDataFormat, &size, &source) == noErr else { throw invalid }
        let rate = source.mSampleRate
        guard start.isFinite, end.isFinite, start >= 0, start < end, end <= 86_400,
              rate > 0, rate <= 384_000, (1...32).contains(source.mChannelsPerFrame),
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate,
                                         channels: source.mChannelsPerFrame, interleaved: false),
              ExtAudioFileSetProperty(audio, kExtAudioFileProperty_ClientDataFormat, size, format.streamDescription) == noErr,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_384),
              let channels = buffer.floatChannelData else { throw invalid }
        let first = AVAudioFramePosition((start * rate).rounded())
        let last = AVAudioFramePosition((end * rate).rounded())
        guard last > first, ExtAudioFileSeek(audio, first) == noErr else { throw invalid }
        var remaining = last - first
        var header = try JSONSerialization.data(withJSONObject: ["rate": rate, "frames": remaining, "texts": texts])
        header.append(10)
        try input.write(contentsOf: header)
        var scale = 1 / Float(format.channelCount)
        while remaining > 0 {
            var count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(buffer.frameCapacity)))
            buffer.frameLength = count
            guard ExtAudioFileRead(audio, &count, buffer.mutableAudioBufferList) == noErr, count > 0 else { throw invalid }
            let frames = Int(count)
            if format.channelCount > 1 {
                for channel in 1..<Int(format.channelCount) {
                    vDSP_vadd(channels[0], 1, channels[channel], 1, channels[0], 1, vDSP_Length(frames))
                }
                vDSP_vsmul(channels[0], 1, &scale, channels[0], 1, vDSP_Length(frames))
            }
            try input.write(contentsOf: Data(bytes: channels[0], count: frames * MemoryLayout<Float>.size))
            remaining -= AVAudioFramePosition(frames)
        }
    }

    private func receive(from output: FileHandle, texts: [String], start: Double, end: Double) throws -> [PodcastSentence] {
        var line = Data()
        var bytes = [UInt8](repeating: 0, count: 8192)
        while line.last != 10 {
            // FileHandle.read(upToCount:) can wait for a full buffer on a pipe.
            // The worker keeps stdout open while waiting for the next request.
            let n = Darwin.read(output.fileDescriptor, &bytes, 8192)
            if n < 0 && errno == EINTR { continue }
            guard n > 0, line.count + n <= 1_048_576 else { throw CocoaError(.fileReadCorruptFile) }
            line.append(contentsOf: bytes.prefix(n))
        }
        let times = try JSONDecoder().decode([[Double]].self, from: line)
        guard times.count == texts.count else { throw CocoaError(.fileReadCorruptFile) }
        let cues = try zip(times, texts).map { pair, text in
            guard pair.count == 2, pair[0] >= -0.001, pair[1] <= end - start + 0.001 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return PodcastSentence(start: max(start, start + pair[0]), end: min(end, start + pair[1]), text: text)
        }
        guard PodcastSentences.validated(cues, texts: texts, start: start, end: end) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return cues
    }
}
