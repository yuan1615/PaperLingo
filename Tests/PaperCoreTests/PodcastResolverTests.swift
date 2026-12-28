import Foundation
@_spi(Testing) import PaperCore

final class PodcastResolverTests {
    private func resolve(_ link: String, fetch: (URL) async throws -> Data) async throws -> PodcastSource {
        try await PodcastResolver.resolveApple(link) { url in
            (try await fetch(url), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }

    func testCanonicalRedirects() async throws {
        let link = "https://podcasts.apple.com/cn/podcast/example/id123?i=456"
        let canonical = link.replacingOccurrences(of: "/example/", with: "/episode-name/")
        let page = Data("""
        <script id="serialized-server-data">{"data":[{"data":{"pageAdamId":"456","shelves":[{"items":[
          {"contextAction":{"episodeOffer":{"contentId":"456","title":"Lesson","mediaType":"audio","streamUrl":"https://media.example.com/lesson.mp3.m4a","duration":720,"showOffer":{"adamId":"123","title":"Example"}}}}
        ]}]}}]}</script>
        """.utf8)
        func redirect(_ url: URL, _ target: String, status: Int = 301) -> (Data, HTTPURLResponse) {
            (Data(), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Location": target])!)
        }
        var calls: [String] = []
        let result = try await PodcastResolver.resolveApple(link) { url in
            calls.append(url.absoluteString)
            if url.absoluteString == link { return redirect(url, canonical + "&tracking=example#part") }
            return (page, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        XCTAssertEqual(calls, [link, canonical])
        XCTAssertEqual(result.pageURL.absoluteString, link)
        XCTAssertEqual(result.title, "Lesson")
        XCTAssertEqual(result.id, "456")

        for target in [link, canonical + "0", canonical + "&i=456",
                       canonical.replacingOccurrences(of: "id123", with: "id999"),
                       canonical.replacingOccurrences(of: "https:", with: "http:"),
                       canonical.replacingOccurrences(of: "apple.com", with: "apple.com.example.org"),
                       canonical.replacingOccurrences(of: "https://", with: "https://name@")] {
            var pages = 0
            do {
                _ = try await PodcastResolver.resolveApple(link) { url in
                    if url.host == "itunes.apple.com" { throw URLError(.timedOut) }
                    pages += 1
                    return redirect(url, target)
                }
                fail("Invalid podcast redirect succeeded")
            } catch { XCTAssertEqual(pages, 1) }
        }
        var redirects = 0
        do {
            _ = try await PodcastResolver.resolveApple(link) { url in
                if url.host == "itunes.apple.com" { throw URLError(.timedOut) }
                redirects += 1
                return redirect(url, "/cn/podcast/lesson-\(redirects)/id123?i=456", status: 308)
            }
            fail("Infinite podcast redirect succeeded")
        } catch { XCTAssertEqual(redirects, 4) }
    }

    func testExactEpisodeAndFallback() async throws {
        let link = "https://podcasts.apple.com/cn/podcast/example/id123?i=456"
        let lookup = Data("""
        {"results":[
            {"wrapperType":"track","trackId":123,"collectionId":123},
            {"wrapperType":"podcastEpisode","trackId":999,"collectionId":123,"collectionName":"Show","trackName":"Newest","episodeUrl":"https://media.example.com/new.mp3"},
            {"wrapperType":"podcastEpisode","trackId":456,"collectionId":999,"collectionName":"Other","trackName":"Wrong show","episodeUrl":"https://media.example.com/other.mp3"},
            {"wrapperType":"podcastEpisode","trackId":456,"collectionId":123,"collectionName":"Show","trackName":"Target","episodeUrl":"https://media.example.com/target.mp3","trackTimeMillis":1800000,"description":"(00:00) Introduction"}
        ]}
        """.utf8)
        let source = try await resolve(link + "&t=15&tracking=example") { url in
            if url.host == "podcasts.apple.com" { throw URLError(.timedOut) }
            XCTAssertEqual(url.host, "itunes.apple.com")
            XCTAssertTrue(url.query?.contains("country=cn") == true)
            return lookup
        }
        XCTAssertEqual(source.id, "456")
        XCTAssertEqual(source.pageURL.absoluteString, link)
        XCTAssertEqual(source.show, "Show")
        XCTAssertEqual(source.title, "Target")
        XCTAssertEqual(source.duration, 1800)
        XCTAssertEqual(source.episodeDescription, "(00:00) Introduction")
        XCTAssertEqual(source.audioURL.lastPathComponent, "target.mp3")

        let page = Data("""
        <script type="application/json" id="serialized-server-data">{"data":[{"data":{"pageAdamId":"456","shelves":[{"items":[
          {"contextAction":{"episodeOffer":{"contentId":"456","title":"Older","mediaType":"audio","streamUrl":"https://media.example.com/archive.mp3","duration":1234,"showOffer":{"adamId":"123","title":"Show"}}}},
          {"text":"Archived notes","episodeOffer":{"contentId":"456"}}
        ]}]}}]}</script>
        """.utf8)
        let archive = try await resolve(link) { $0.host == "podcasts.apple.com" ? page : Data() }
        XCTAssertEqual(archive.audioURL.lastPathComponent, "archive.mp3")
        XCTAssertEqual(archive.duration, 1234)
        XCTAssertEqual(archive.episodeDescription, "Archived notes")
        let foreign = try await resolve(link) { url in
            url.query?.contains("country=us") == true ? lookup : Data()
        }
        XCTAssertEqual(foreign, source)
        do {
            _ = try await resolve(link + "0") { _ in lookup }
            fail("Missing episode selected another record")
        } catch { }
        for invalid in ["https://podcasts.apple.com/cn/podcast/example/id123", link + "&i=111",
                        link.replacingOccurrences(of: "apple.com", with: "apple.com.example.org")] {
            do {
                _ = try await resolve(invalid) { _ in
                    fail("An invalid Apple episode link started a network request")
                    return Data()
                }
                fail("An invalid Apple episode link was accepted")
            } catch { }
        }
        for invalid in ["http://cdn.example.com", "https://127.0.0.1", "https://[::1]",
                        "https://foo.local", "https://name@cdn.example.org", "https://cdn.example.org:8888"] {
            XCTAssertTrue(!PodcastResolver.isPublicMediaURL(URL(string: invalid)!))
        }
        do {
            _ = try await resolve(link) { _ in throw CancellationError() }
            fail("Cancelled resolution unexpectedly succeeded")
        } catch is CancellationError { }
    }
}
