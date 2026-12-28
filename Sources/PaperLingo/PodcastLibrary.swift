import AppKit
import Foundation
import PaperCore

struct PodcastEpisode: Codable, Identifiable {
    let source: PodcastSource
    let added: Date
    let duration: Double
    let audioExtension: String
    let captions: [PodcastCaption]
    var parts: [PodcastPart]
    var id: String { source.id }
    var completed: Int { parts.filter { $0.transcript != nil }.count }
    var hasText: Bool { parts.contains { !($0.transcript ?? "").isEmpty } }
    var finished: Bool { completed == parts.count && hasText }
    var pendingTiming: [Int] {
        parts.indices.filter { !(parts[$0].transcript ?? "").isEmpty && parts[$0].sentences == nil }
    }
    var paper: Paper {
        Paper(id: "podcast:" + id, title: source.title, filename: "", kind: "PODCAST",
              source: source.pageURL.absoluteString, added: added)
    }

    func article(useCaptions: Bool) -> [PodcastBlock] {
        parts.compactMap { part in
            let text: String
            let sentences: [PodcastSentence]
            if useCaptions {
                let local = captions.filter { $0.start >= part.mediaStart && $0.start < part.mediaEnd }
                text = local.map(\.text).joined(separator: "\n")
                sentences = local.flatMap {
                    PodcastSentences.estimate(PodcastSentences.split($0.text), start: $0.start, end: min(duration, $0.end))
                }
            } else {
                guard let transcript = part.transcript else { return nil }
                text = transcript
                sentences = part.sentences ?? PodcastSentences.estimate(PodcastSentences.split(text),
                                                                         start: part.mediaStart, end: part.mediaEnd)
            }
            return PodcastBlock(start: part.start, heading: part.heading, paragraphs: PodcastArticle.paragraphs(text),
                                sentences: sentences)
        }
    }
}

struct PodcastBlock: Equatable {
    let start: Double
    let heading: String?
    let paragraphs: [String]
    let sentences: [PodcastSentence]
}

@MainActor final class PodcastLibrary: ObservableObject {
    @Published private(set) var episodes: [PodcastEpisode] = []
    @Published private(set) var selectedID: String?
    @Published private(set) var status = ""
    @Published private(set) var fraction = 0.0
    @Published private(set) var busy = false
    @Published private(set) var importing = false
    @Published var message: String?
    @Published var useCaptions = false
    @Published var link = ""
    @Published private(set) var aligning = false
    @Published private(set) var alignmentIssue: String?
    private var alignmentTask: Task<Void, Never>?
    private var aligner: PodcastAligner?
    private var pausedAlignmentID: String?
    private let python, script, model: URL
    var canAlign: Bool {
        files.isExecutableFile(atPath: python.path) && files.isReadableFile(atPath: script.path)
            && files.isReadableFile(atPath: model.path)
    }
    let playback = PodcastPlayback()
    private let directory: URL
    private let client: () throws -> OpenAIClient
    private var job: Task<Void, Never>?
    private let files = FileManager.default
    var current: PodcastEpisode? { episodes.first { $0.id == selectedID } }

    init(directory: URL, client: @escaping () throws -> OpenAIClient, runtime: URL, work: URL) {
        self.directory = directory.appendingPathComponent("Podcasts", isDirectory: true)
        self.client = client
        python = runtime.appendingPathComponent("venv/bin/python")
        script = (Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")).appendingPathComponent("engine/align_podcast.py")
        let path = "models/wav2vec2-base-960h/model.safetensors"
        let installed = work.appendingPathComponent(path)
        model = FileManager.default.fileExists(atPath: installed.path) ? installed : runtime.appendingPathComponent(path)
        let folders = (try? files.contentsOfDirectory(at: self.directory, includingPropertiesForKeys: nil,
                                                        options: .skipsHiddenFiles)) ?? []
        for url in folders where Self.validID(url.lastPathComponent) {
            do {
                let data = try Data(contentsOf: url.appendingPathComponent("episode.json"))
                var entry = try JSONDecoder().decode(PodcastEpisode.self, from: data)
                guard entry.id == url.lastPathComponent, Self.extensions.contains(entry.audioExtension),
                      entry.duration > 0, !entry.parts.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
                for index in entry.parts.indices {
                    let part = entry.parts[index]
                    if let cues = part.sentences, !PodcastSentences.validated(cues,
                            texts: PodcastSentences.split(part.transcript ?? ""),
                            start: part.mediaStart, end: part.mediaEnd) {
                        entry.parts[index].sentences = nil
                    }
                }
                episodes.append(entry)
            } catch {
                message = "有一集资料无法读取，原文件仍保存在播客目录。"
            }
        }
        episodes.sort { $0.added > $1.added }
        let last = UserDefaults.standard.string(forKey: "podcastLastEpisode")
        selectedID = episodes.first { $0.id == last }?.id ?? episodes.first?.id
        useCaptions = current.map { !$0.hasText && !$0.captions.isEmpty } ?? false
    }

    private static let extensions: Set<String> = ["mp3", "m4a", "mp4", "aac", "wav"]
    private static func validID(_ id: String) -> Bool {
        (1...18).contains(id.utf8.count) && id.utf8.allSatisfy { (48...57).contains($0) }
    }
    private func folder(_ id: String) -> URL { directory.appendingPathComponent(id, isDirectory: true) }
    func audioURL(_ entry: PodcastEpisode) -> URL {
        folder(entry.id).appendingPathComponent("audio." + entry.audioExtension)
    }

    func select(_ id: String) {
        guard !busy || id == selectedID, let episode = episodes.first(where: { $0.id == id }) else { return }
        if selectedID != id {
            stopAlignment()
            playback.close()
            selectedID = id
            message = nil
        }
        useCaptions = !episode.hasText && !episode.captions.isEmpty
        UserDefaults.standard.set(id, forKey: "podcastLastEpisode")
        preparePlayer()
    }
    func preparePlayer() {
        guard let episode = current else { return }
        playback.prepare(file: audioURL(episode), id: episode.id, duration: episode.duration)
        alignSentences()
    }

    func importLink(_ raw: String, transcribe: Bool = false) {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !busy else { return }
        link = value
        importing = true
        run("正在查找单集…") { [self] in
            let existing = episodes.first { $0.source.pageURL.absoluteString == value }
            let source: PodcastSource
            if let existing { source = existing.source }
            else { source = try await PodcastResolver.resolve(value) }
            try Task.checkCancellation()
            guard Self.validID(source.id) else { throw AppError.message("无效的单集编号。") }
            if let other = episodes.first(where: { $0.id == source.id }) {
                if !files.fileExists(atPath: audioURL(other).path) {
                    status = "正在恢复本机音频…"
                    try await acquire(source, destination: audioURL(other))
                    playback.close()
                }
            } else {
                try await addEpisode(source)
            }
            stopAlignment()
            playback.close()
            selectedID = source.id
            select(source.id)
            link = ""
            importing = false
            if transcribe { try await transcribeRemaining() }
        }
    }

    private func acquire(_ source: PodcastSource, destination: URL) async throws {
        let original = await PodcastLocalLibrary.cached { PodcastLocalLibrary.localAudio(for: source.id) }
        try Task.checkCancellation()
        if let original {
            let copy = destination.deletingLastPathComponent()
                .appendingPathComponent(UUID().uuidString).appendingPathExtension(original.pathExtension)
            defer { try? files.removeItem(at: copy) }
            do {
                try await Task.detached(priority: .userInitiated) {
                    try FileManager.default.copyItem(at: original, to: copy)
                }.value
                _ = try await PodcastAudio.duration(of: copy)
                try Task.checkCancellation()
                try files.moveItem(at: copy, to: destination)
                return
            } catch {
                try Task.checkCancellation()
            }
        }
        status = "正在下载原声…"
        try await PodcastAudio.download(source.audioURL, to: destination) { [weak self] value in
            Task { @MainActor in
                guard let self, self.status == "正在下载原声…" else { return }
                self.fraction = value
            }
        }
    }

    private func addEpisode(_ source: PodcastSource) async throws {
        let final = folder(source.id)
        guard !files.fileExists(atPath: final.path) else { throw AppError.message("该集的本地目录已存在，请检查播客资料。") }
        let staging = directory.appendingPathComponent(".import-" + UUID().uuidString)
        try files.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: staging) }
        let ext = source.audioURL.pathExtension.lowercased()
        let audioExtension = Self.extensions.contains(ext) ? ext : "mp3"
        let requested = staging.appendingPathComponent("audio." + audioExtension)
        status = "正在准备本机音频…"
        try await acquire(source, destination: requested)
        let file = try PodcastAudio.normalizedFile(requested)
        let duration = try await PodcastAudio.duration(of: file)
        status = "正在检查本机字幕…"
        fraction = 0
        let captions = await PodcastLocalLibrary.cached {
            PodcastLocalLibrary.captions(for: source.id)
        } ?? []
        try Task.checkCancellation()
        let planned = PodcastArticle.parts(description: source.episodeDescription, duration: duration)
        let targets = planned.dropFirst().map(\.start)
        let pauses = try await PodcastAudio.speechBreaks(file: file, targets: targets)
        let parts = PodcastArticle.parts(description: source.episodeDescription, duration: duration,
                                         breaks: pauses)
        guard !parts.isEmpty else { throw AppError.message("单集音频时长无效或超过 24 小时。") }
        let episode = PodcastEpisode(source: source, added: Date(), duration: duration,
                                     audioExtension: file.pathExtension, captions: captions, parts: parts)
        try JSONEncoder().encode(episode).write(to: staging.appendingPathComponent("episode.json"), options: .atomic)
        try files.moveItem(at: staging, to: final)
        episodes.insert(episode, at: 0)
    }

    func transcribe() {
        guard !busy, current != nil else { return }
        run("正在准备转录…") { [self] in try await transcribeRemaining() }
    }

    private func transcribeRemaining() async throws {
        guard var entry = current, !entry.finished else { return }
        status = "正在读取钥匙串…"
        let api = try client()
        let file = audioURL(entry)
        if !entry.hasText && entry.completed == entry.parts.count {
            for index in entry.parts.indices { entry.parts[index].transcript = nil }
            try save(entry)
        }
        for index in entry.parts.indices where entry.parts[index].transcript == nil {
            try Task.checkCancellation()
            let part = entry.parts[index]
            status = "OpenAI 正在转录 · \(index + 1) / \(entry.parts.count)"
            fraction = Double(index) / Double(entry.parts.count)
            let audio = try await PodcastAudio.chunk(file: file, start: part.mediaStart, end: part.mediaEnd)
            let context = [entry.source.show, entry.source.title, part.heading].compactMap { $0 }.joined(separator: ". ")
            let result = try await api.transcribePodcast(audio: audio, filename: "podcast.m4a",
                                                       prompt: String(context.prefix(500)))
            try Task.checkCancellation()
            // A previous paragraph may have finished aligning during this API request.
            guard var latest = current, latest.id == entry.id else { throw CancellationError() }
            latest.parts[index].transcript = result
            latest.parts[index].sentences = nil
            try save(latest)
            entry = latest
            alignSentences()
            if !result.isEmpty && entry.completed == 1 { useCaptions = false }
        }
        guard entry.hasText else { throw AppError.message("没有识别到可用的对白，请检查原声后重试。") }
        useCaptions = false
    }

    func pauseAlignment() {
        pausedAlignmentID = selectedID
        stopAlignment()
    }

    func stopAlignment() {
        alignmentTask?.cancel()
        aligner?.stop()
        alignmentTask = nil
        aligner = nil
        aligning = false
        alignmentIssue = nil
    }

    // Acoustic alignment runs locally and independently of paid transcription.
    // Always merge one finished part into the latest episode to preserve resume data.
    func alignSentences(resume: Bool = false) {
        guard alignmentTask == nil, canAlign, let episode = current, !episode.pendingTiming.isEmpty else { return }
        if resume { pausedAlignmentID = nil }
        guard pausedAlignmentID != episode.id else { return }
        let id = episode.id, file = audioURL(episode)
        let worker = PodcastAligner(python: python, script: script, model: model)
        aligner = worker
        aligning = true
        alignmentIssue = nil
        alignmentTask = Task { [weak self] in
            defer {
                worker.stop()
                if let self, self.aligner === worker {
                    self.alignmentTask = nil
                    self.aligner = nil
                    self.aligning = false
                }
            }
            var attempted = Set<Int>()
            while !Task.isCancelled, let self, let snapshot = self.current, snapshot.id == id,
                  let index = snapshot.pendingTiming.first(where: { !attempted.contains($0) }) {
                attempted.insert(index)
                let part = snapshot.parts[index]
                let texts = PodcastSentences.split(part.transcript ?? "")
                do {
                    let cues = try await worker.align(file: file, texts: texts, start: part.mediaStart, end: part.mediaEnd)
                    try Task.checkCancellation()
                    guard var latest = self.current, latest.id == id,
                          latest.parts[index].transcript == part.transcript else { return }
                    latest.parts[index].sentences = cues
                    try self.save(latest)
                } catch {
                    if Task.isCancelled { return }
                    self.alignmentIssue = "部分句子暂用估算时间，点击可在本机重新对齐。"
                }
            }
        }
    }

    private func save(_ episode: PodcastEpisode) throws {
        let file = folder(episode.id).appendingPathComponent("episode.json")
        try JSONEncoder().encode(episode).write(to: file, options: .atomic)
        if let index = episodes.firstIndex(where: { $0.id == episode.id }) { episodes[index] = episode }
    }

    private func run(_ label: String, operation: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        message = nil
        status = label
        fraction = 0
        job = Task {
            defer { busy = false; importing = false; status = ""; fraction = 0; job = nil }
            do { try await operation() }
            catch {
                guard !Task.isCancelled else { return }
                message = (importing ? "单集未导入。" : "") + error.localizedDescription
            }
        }
    }

    func cancel() { job?.cancel() }
    func removeCurrent() {
        guard let episode = current, !busy else { return }
        stopAlignment()
        playback.close()
        do {
            try files.trashItem(at: folder(episode.id), resultingItemURL: nil)
            episodes.removeAll { $0.id == episode.id }
            selectedID = nil
            if let next = episodes.first { select(next.id) }
        } catch { message = error.localizedDescription }
    }
}
