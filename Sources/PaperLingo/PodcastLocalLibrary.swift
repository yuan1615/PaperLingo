import CSQLite
import Foundation

struct PodcastCaption: Codable, Equatable, Sendable {
    let start: Double
    let end: Double
    let text: String
}

/// Optional, read-only access to an episode the user explicitly imported.
/// Apple Podcasts owns these files and may move or evict them at any time.
enum PodcastLocalLibrary {
    private static let group = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/243LU875E5.groups.com.apple.podcasts", isDirectory: true)
    private static let cache = group.appendingPathComponent("Library/Cache", isDirectory: true)
    private static let reads = DispatchQueue(label: "PaperLingo.PodcastCache", qos: .utility)

    // macOS may suspend a read of another app's container pending a privacy decision.
    // Bound only optional lookups. A late result must never write into an import directory.
    static func cached<Value: Sendable>(_ read: @escaping @Sendable () -> Value?) async -> Value? {
        guard !Task.isCancelled else { return nil }
        let (stream, continuation) = AsyncStream<Value>.makeStream()
        let deadline = DispatchTime.now() + .seconds(2)
        DispatchQueue.global().asyncAfter(deadline: deadline) { continuation.finish() }
        reads.async {
            defer { continuation.finish() }
            if DispatchTime.now() < deadline, let value = read() { continuation.yield(value) }
        }
        var iterator = stream.makeAsyncIterator()
        return await iterator.next()
    }

    static func localAudio(for episodeID: String) -> URL? {
        guard let raw = lookup(.audio, episodeID: episodeID),
              let url = URL(string: raw), url.isFileURL, (url.host ?? "").isEmpty,
              url.query == nil, url.fragment == nil,
              ["mp3", "m4a", "aac", "mp4", "wav"].contains(url.pathExtension.lowercased()),
              let file = regularFile(url, under: cache),
              file.pathExtension.lowercased() == url.pathExtension.lowercased() else { return nil }
        return file
    }

    static func captions(for episodeID: String) -> [PodcastCaption] {
        guard let identifier = lookup(.captions, episodeID: episodeID),
              identifier.hasSuffix("/transcript_\(episodeID).ttml"),
              !identifier.split(separator: "/").contains("..") else { return [] }
        let directory = cache.appendingPathComponent("Assets/TTML", isDirectory: true)
        for name in [identifier + "-\(episodeID).ttml", identifier] {
            guard let file = regularFile(directory.appendingPathComponent(name), under: directory),
                  let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  size <= 16_000_000, let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { continue }
            let parser = XMLParser(data: data)
            parser.shouldProcessNamespaces = true
            parser.shouldResolveExternalEntities = false
            parser.externalEntityResolvingPolicy = .never
            let reader = CaptionReader()
            parser.delegate = reader
            if parser.parse(), !reader.captions.isEmpty { return reader.captions }
        }
        return []
    }

    private static func regularFile(_ url: URL, under directory: URL) -> URL? {
        let prefix = directory.standardizedFileURL.path + "/"
        guard url.standardizedFileURL.path.hasPrefix(prefix) else { return nil }
        let resolved = url.resolvingSymlinksInPath().standardizedFileURL
        guard resolved.path.hasPrefix(prefix),
              let values = try? resolved.resourceValues(forKeys: [.isRegularFileKey, .isReadableKey, .fileSizeKey]),
              values.isRegularFile == true, values.isReadable == true, (values.fileSize ?? 0) > 0 else { return nil }
        return resolved
    }

    private enum Column: String {
        case audio = "ZASSETURL"
        case captions = "ZTRANSCRIPTIDENTIFIER"
    }

    private static func lookup(_ column: Column, episodeID: String) -> String? {
        guard let id = Int64(episodeID), id > 0, String(id) == episodeID else { return nil }
        let database = group.appendingPathComponent("Documents/MTLibrary.sqlite")
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard sqlite3_open_v2(database.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return nil }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let sql = "SELECT \(column.rawValue) FROM ZMTEPISODE WHERE ZSTORETRACKID = ? AND \(column.rawValue) IS NOT NULL LIMIT 1"
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_bind_int64(statement, 1, id) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW, let raw = sqlite3_column_text(statement, 0) else { return nil }
        return String(cString: raw)
    }
}

/// Each TTML paragraph contains nested sentence and word spans. Preserve the
/// spacing in their text nodes, including whitespace preceding individual words.
private final class CaptionReader: NSObject, XMLParserDelegate {
    private(set) var captions: [PodcastCaption] = []
    private var bounds: (start: Double, end: Double)?
    private var text = ""

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        if elementName == "br", bounds != nil { text.append(" ") }
        guard elementName == "p", let start = time(attributeDict["begin"]),
              let end = time(attributeDict["end"]), end > start else { return }
        bounds = (start, end)
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if bounds != nil { text.append(string) }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        guard elementName == "p", let range = bounds else { return }
        bounds = nil
        let paragraph = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !paragraph.isEmpty {
            captions.append(PodcastCaption(start: range.start, end: range.end, text: paragraph))
        }
    }

    private func time(_ value: String?) -> Double? {
        guard var value else { return nil }
        if value.hasSuffix("s") { value.removeLast() }
        let components = value.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...3).contains(components.count) else { return nil }
        var seconds = 0.0
        for part in components {
            guard let number = Double(part), number >= 0 else { return nil }
            seconds = seconds * 60 + number
        }
        return seconds.isFinite ? seconds : nil
    }
}
