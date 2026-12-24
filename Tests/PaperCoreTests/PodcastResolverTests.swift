import Foundation
@_spi(Testing) import PaperCore

final class PodcastResolverTests {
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
        let source = try await PodcastResolver.resolve(link + "&t=15&tracking=example") { url in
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
        let archive = try await PodcastResolver.resolve(link) { $0.host == "podcasts.apple.com" ? page : Data() }
        XCTAssertEqual(archive.audioURL.lastPathComponent, "archive.mp3")
        XCTAssertEqual(archive.duration, 1234)
        XCTAssertEqual(archive.episodeDescription, "Archived notes")
        let foreign = try await PodcastResolver.resolve(link) { url in
            url.query?.contains("country=us") == true ? lookup : Data()
        }
        XCTAssertEqual(foreign, source)
        do {
            _ = try await PodcastResolver.resolve(link + "0") { _ in lookup }
            fail("Missing episode selected another record")
        } catch { }
        for invalid in ["https://podcasts.apple.com/cn/podcast/example/id123", link + "&i=111",
                        link.replacingOccurrences(of: "apple.com", with: "apple.com.example.org")] {
            do {
                _ = try await PodcastResolver.resolve(invalid) { _ in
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
            _ = try await PodcastResolver.resolve(link) { _ in throw CancellationError() }
            fail("Cancelled resolution unexpectedly succeeded")
        } catch is CancellationError { }
    }
}
