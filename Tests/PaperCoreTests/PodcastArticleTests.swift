import Foundation
import PaperCore

final class PodcastArticleTests {
    func testChaptersAndSpeechBreaks() throws {
        let notes = """
        (0:00) Opening
        [01:16] Ideas & research
        8:20 – Conclusion
        """
        let html = """
        <p>(0:00) Opening</p><p>[01:16] Ideas &amp; research</p><p>8:20 &ndash; Conclusion</p>
        """
        let plain = PodcastArticle.parts(description: notes, duration: 620)
        XCTAssertEqual(plain, PodcastArticle.parts(description: html, duration: 620))
        XCTAssertEqual(plain.map(\.start), [0, 76, 288, 500])
        XCTAssertEqual(plain.compactMap(\.heading), ["Opening", "Ideas & research", "Conclusion"])
        XCTAssertTrue(plain.allSatisfy { $0.start == $0.mediaStart && $0.end == $0.mediaEnd })

        let breaks: [Double] = [.nan, 700, .infinity, -100, 71, 505, 505, 299.5, 74, 77.75, 265]
        let adjusted = PodcastArticle.parts(description: html, duration: 620, breaks: breaks)
        XCTAssertEqual(adjusted.map(\.start), [0, 76, 299.5, 500])
        XCTAssertEqual(adjusted.map(\.mediaStart), [0, 77.75, 299.5, 505])
        XCTAssertEqual(adjusted.map(\.mediaEnd), [77.75, 299.5, 505, 620])
        XCTAssertEqual(adjusted.map(\.heading), plain.map(\.heading))
        let encoded = try JSONEncoder().encode(adjusted)
        XCTAssertEqual(try JSONDecoder().decode([PodcastPart].self, from: encoded), adjusted)
        let older = Data(#"{"start":3,"end":42,"heading":"Previous","transcript":"Text."}"#.utf8)
        let legacy = try JSONDecoder().decode(PodcastPart.self, from: older)
        XCTAssertEqual(legacy.mediaStart, 3)
        XCTAssertEqual(legacy.mediaEnd, 42)
        XCTAssertEqual(legacy.transcript, "Text.")
        XCTAssertTrue(legacy.sentences == nil)
        var aligned = legacy
        aligned.sentences = [PodcastSentence(start: 3.25, end: 5.8, text: "Text.")]
        XCTAssertEqual(try JSONDecoder().decode(PodcastPart.self, from: JSONEncoder().encode(aligned)), aligned)

        let missed = PodcastArticle.parts(description: notes, duration: 620, breaks: [82, 271, 494])
        XCTAssertEqual(missed, plain)
        let crowded = PodcastArticle.parts(description: "0:05 Part A\n0:06 Part B\n0:07 Part C",
                                           duration: 10, breaks: [0, 4.8, 6.3, 6.6, 10])
        XCTAssertEqual(crowded.compactMap(\.heading), ["Part A", "Part B", "Part C"])
        XCTAssertTrue(crowded.allSatisfy { $0.mediaEnd - $0.mediaStart >= 1 })
        let long = PodcastArticle.parts(description: "1:00:01 Chapter\n1:00:01 Repeat\n75:60 Invalid\n0:40 Earlier",
                                        duration: 86_400, breaks: [299, 3500, 3603, 80_000])
        XCTAssertEqual(long.compactMap(\.heading), ["Chapter"])
        XCTAssertEqual(long.first?.mediaStart, 0)
        XCTAssertEqual(long.last?.mediaEnd, 86_400)
        XCTAssertTrue(long.allSatisfy { $0.mediaEnd > $0.mediaStart && $0.mediaEnd - $0.mediaStart <= 330 })
        XCTAssertTrue(zip(long, long.dropFirst()).allSatisfy { $0.end == $1.start && $0.mediaEnd == $1.mediaStart })
        for duration in [Double.nan, .infinity, -1, 0, 86_401] {
            XCTAssertTrue(PodcastArticle.parts(description: "", duration: duration).isEmpty)
        }
    }

    func testArticleFormatting() throws {
        XCTAssertEqual(PodcastArticle.clock(3_227.9), "53:47")
        XCTAssertEqual(PodcastArticle.clock(3_602), "1:00:02")
        XCTAssertEqual(PodcastArticle.clock(.infinity), "0:00")
        XCTAssertEqual(PodcastArticle.paragraphs("  First speaker.  \n\n Second speaker! "), ["First speaker.", "Second speaker!"])
        XCTAssertEqual(PodcastArticle.paragraphs(" \n   "), [])
        let sentences = (1...40).map { "The speaker considers example \($0)." }.joined(separator: " ")
        let paragraphs = PodcastArticle.paragraphs(sentences)
        XCTAssertTrue(paragraphs.count > 1)
        XCTAssertTrue(paragraphs.allSatisfy { $0.hasSuffix(".") })
        XCTAssertEqual(paragraphs.joined(separator: " "), sentences)
        let single = "“" + String(repeating: "extraordinary ", count: 65) + "🌱.”"
        XCTAssertEqual(PodcastArticle.paragraphs(single), [single])
    }
}
