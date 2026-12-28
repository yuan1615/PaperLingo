import Foundation

public struct PodcastSource: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let show: String
    public let pageURL: URL
    public let audioURL: URL
    public let duration: Double?
    public let episodeDescription: String

    public init(id: String, title: String, show: String, pageURL: URL, audioURL: URL,
                duration: Double?, episodeDescription: String = "") {
        self.id = id
        self.title = title
        self.show = show
        self.pageURL = pageURL
        self.audioURL = audioURL
        self.duration = duration
        self.episodeDescription = episodeDescription
    }
}

public enum PodcastResolver {
    private typealias Object = [String: Any]

    private struct EpisodeLink {
        let showID: String
        let episodeID: String
        let country: String
        let page: URL

        init(_ link: String) throws {
            let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
            guard var parts = URLComponents(string: trimmed),
                  parts.scheme?.lowercased() == "https", parts.host?.lowercased() == "podcasts.apple.com",
                  parts.user == nil, parts.password == nil, parts.port == nil || parts.port == 443 else {
                throw ResearchError.message("请粘贴 Apple 播客的 HTTPS 单集链接。")
            }
            let path = parts.path.split(separator: "/")
            let ids = (parts.queryItems ?? []).filter { $0.name == "i" }
            guard path.contains("podcast"), let last = path.last, last.hasPrefix("id"),
                  ids.count == 1, let episode = ids.first?.value,
                  Self.isID(episode), Self.isID(String(last.dropFirst(2))) else {
                throw ResearchError.message("请在 Apple 播客中分享具体单集，链接需包含节目编号和 ?i= 单集编号。")
            }
            showID = String(last.dropFirst(2))
            episodeID = episode
            let region = path.first?.lowercased() ?? ""
            country = region.count == 2 && region.utf8.allSatisfy { (97...122).contains($0) } ? region : "us"
            // Do not store shared tracking parameters or a sender's playback position.
            parts.queryItems = ids
            parts.fragment = nil
            guard let url = parts.url else { throw ResearchError.message("无法识别这个 Apple 播客链接。") }
            page = url
        }

        private static func isID(_ value: String) -> Bool {
            (1...18).contains(value.utf8.count) && value.first != "0" && value.utf8.allSatisfy { (48...57).contains($0) }
        }

        func lookup(_ region: String) -> URL {
            // Both variables consist entirely of validated ASCII letters or digits.
            URL(string: "https://itunes.apple.com/lookup?id=\(showID)&country=\(region)&entity=podcastEpisode&limit=200")!
        }

        func source(title: String?, show: String?, media: String?, duration: Double?, description: String?) -> PodcastSource? {
            guard let title, !title.isEmpty, let show, !show.isEmpty,
                  let media, let url = URL(string: media), PodcastResolver.isPublicMediaURL(url) else { return nil }
            return PodcastSource(id: episodeID, title: title, show: show, pageURL: page, audioURL: url,
                                 duration: duration.flatMap { $0 > 0 && $0.isFinite ? $0 : nil },
                                 episodeDescription: description ?? "")
        }
    }

    /// The publisher's CDN and every media redirect must use a public HTTPS hostname.
    public static func isPublicMediaURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.port == nil || url.port == 443,
              url.user == nil, url.password == nil, let host = url.host?.lowercased(),
              !host.hasSuffix(".home.arpa") else { return false }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, let suffix = labels.last,
              !["local", "localhost", "internal", "lan"].contains(suffix),
              suffix.first?.isLetter == true else { return false }
        return labels.allSatisfy { label in
            !label.isEmpty && label.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
        }
    }

    public static func resolve(_ link: String) async throws -> PodcastSource {
        let config = URLSessionConfiguration.ephemeral
        config.urlCredentialStorage = nil
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        // Refuse automatic redirects. Only the public episode page can make a
        // fresh request to a verified canonical URL for the same episode.
        let session = ModelHTTPSession.make(configuration: config)
        defer { session.invalidateAndCancel() }
        return try await resolveApple(link) { url in
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            return (data, http)
        }
    }

    @_spi(Testing) public static func resolveApple(
        _ link: String, request: (URL) async throws -> (Data, HTTPURLResponse)
    ) async throws -> PodcastSource {
        let item = try EpisodeLink(link)
        // Resolve the exact episode before waiting on the much larger show catalogue.
        var candidates = [item.page, item.lookup(item.country)]
        if item.country != "us" { candidates.append(item.lookup("us")) }
        var reachedApple = false
        for candidate in candidates {
            try Task.checkCancellation()
            do {
                var url = candidate
                var visited = Set<URL>()
                while visited.count < 4, visited.insert(url).inserted {
                    let (data, response) = try await request(url)
                    try Task.checkCancellation()
                    guard data.count <= 16 * 1024 * 1024 else { break }
                    if response.statusCode == 200 {
                        reachedApple = true
                        let source = candidate == item.page ? pageSource(data, item) : lookupSource(data, item)
                        if let source { return source }
                        break
                    }
                    guard candidate == item.page, [301, 302, 303, 307, 308].contains(response.statusCode),
                          let location = response.value(forHTTPHeaderField: "Location"),
                          let target = URL(string: location, relativeTo: url)?.absoluteURL,
                          let next = try? EpisodeLink(target.absoluteString),
                          next.showID == item.showID, next.episodeID == item.episodeID else { break }
                    url = next.page
                }
            } catch {
                if error is CancellationError || (error as? URLError)?.code == .cancelled { throw CancellationError() }
            }
        }
        throw ResearchError.message(reachedApple
            ? "Apple 播客中未找到这集的公开音频，请核对单集链接或确认该集可公开播放。"
            : "暂时无法连接 Apple 播客，请检查网络后重试。")
    }

    private static func lookupSource(_ data: Data, _ item: EpisodeLink) -> PodcastSource? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? Object,
              let rows = root["results"] as? [Object] else { return nil }
        for row in rows where row["wrapperType"] as? String == "podcastEpisode" {
            guard (row["collectionId"] as? NSNumber)?.stringValue == item.showID,
                  (row["trackId"] as? NSNumber)?.stringValue == item.episodeID,
                  row["episodeContentType"] as? String != "video" else { continue }
            let seconds = (row["trackTimeMillis"] as? Double).map { $0 / 1000 }
            return item.source(title: row["trackName"] as? String, show: row["collectionName"] as? String,
                               media: row["episodeUrl"] as? String, duration: seconds,
                               description: row["description"] as? String ?? row["shortDescription"] as? String)
        }
        return nil
    }

    private static func pageSource(_ data: Data, _ item: EpisodeLink) -> PodcastSource? {
        guard let html = String(data: data, encoding: .utf8),
              let start = html.range(of: "id=\"serialized-server-data\">"),
              let end = html.range(of: "</script>", range: start.upperBound..<html.endIndex),
              let root = try? JSONSerialization.jsonObject(with: Data(html[start.upperBound..<end.lowerBound].utf8)) as? Object,
              let pages = root["data"] as? [Object] else { return nil }
        for entry in pages {
            guard let page = entry["data"] as? Object, page["pageAdamId"] as? String == item.episodeID,
                  let shelves = page["shelves"] as? [Object] else { continue }
            let items = shelves.flatMap { $0["items"] as? [Object] ?? [] }
            for row in items {
                guard let action = row["contextAction"] as? Object, let offer = action["episodeOffer"] as? Object,
                      offer["contentId"] as? String == item.episodeID, offer["mediaType"] as? String == "audio",
                      let show = offer["showOffer"] as? Object, show["adamId"] as? String == item.showID else { continue }
                let description = items.first { ($0["episodeOffer"] as? Object)?["contentId"] as? String == item.episodeID }?["text"]
                return item.source(title: offer["title"] as? String, show: show["title"] as? String,
                                   media: offer["streamUrl"] as? String, duration: offer["duration"] as? Double,
                                   description: description as? String)
            }
        }
        return nil
    }
}
