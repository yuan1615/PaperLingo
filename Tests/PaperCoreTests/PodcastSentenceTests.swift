import Foundation
import PaperCore

func runPodcastSentenceChecks() throws {
    let sample = "  Mr. Lee paid $3.14 at the U.S. Embassy. Why? No idea!\r\nDr. A. Jones agreed."
    XCTAssertEqual(PodcastSentences.split(sample), [
        "Mr. Lee paid $3.14 at the U.S. Embassy.", "Why?", "No idea!", "Dr. A. Jones agreed."
    ])
    let bilingual = "中文第一句。第二句呢？真的！\n\nYes. I work in the U.S. We moved here."
    XCTAssertEqual(PodcastSentences.split(bilingual), [
        "中文第一句。", "第二句呢？", "真的！", "Yes.", "I work in the U.S.", "We moved here."
    ])
    XCTAssertEqual(PodcastSentences.split("  \t \r\n "), [])
    XCTAssertEqual(PodcastSentences.split("A new speaker\nThe next turn"), ["A new speaker", "The next turn"])
    for raw in ["“Really?!” 🧠 Another voice: I’m here. So… why?", "他说：“你好。”然后呢？“好！”", sample, bilingual] {
        let joined = PodcastSentences.split(raw).joined()
        XCTAssertEqual(joined.filter { !$0.isWhitespace }, raw.filter { !$0.isWhitespace })
    }

    let texts = ["Yes.", "Here is a much longer sentence.", "怎么了？"]
    let estimated = PodcastSentences.estimate(texts, start: 20, end: 49.2)
    XCTAssertEqual(estimated.map(\.text), texts)
    XCTAssertEqual(estimated.first?.start, 20)
    XCTAssertEqual(estimated.last?.end, 49.2)
    XCTAssertTrue(PodcastSentences.validated(estimated, texts: texts, start: 20, end: 49.2))
    XCTAssertTrue(zip(estimated, estimated.dropFirst()).allSatisfy { $0.end == $1.start })
    if estimated.count == 3 {
        XCTAssertTrue(estimated[1].end - estimated[1].start > estimated[0].end - estimated[0].start)
    }
    let data = try JSONEncoder().encode(estimated)
    XCTAssertEqual(try JSONDecoder().decode([PodcastSentence].self, from: data), estimated)

    let first = PodcastSentence(start: 10.1, end: 12.3, text: "Hello.")
    func accepts(_ start: Double, _ end: Double, text: String = "Ready?") -> Bool {
        let second = PodcastSentence(start: start, end: end, text: text)
        return PodcastSentences.validated([first, second], texts: ["Hello.", "Ready?"], start: 10, end: 15)
    }
    XCTAssertTrue(accepts(12.8, 14.9))
    XCTAssertTrue(!accepts(12.2, 14))
    XCTAssertTrue(!accepts(13, 13))
    XCTAssertTrue(!accepts(12.8, 16))
    XCTAssertTrue(!accepts(.nan, 14))
    XCTAssertTrue(!accepts(13, .infinity))
    XCTAssertTrue(!accepts(13, 14, text: "Revised."))
    XCTAssertTrue(!PodcastSentences.validated([first], texts: [], start: 10, end: 15))
    XCTAssertTrue(!PodcastSentences.validated([first], texts: [first.text], start: 11, end: 15))
    for invalid in [Double.nan, .infinity, 0, -1] {
        XCTAssertTrue(PodcastSentences.estimate(texts, start: 0, end: invalid).isEmpty)
        XCTAssertTrue(!PodcastSentences.validated([], texts: [], start: 0, end: invalid))
    }
    XCTAssertTrue(PodcastSentences.estimate([" "], start: 0, end: 10).isEmpty)
    XCTAssertTrue(PodcastSentences.validated([], texts: [], start: 0, end: 10))
}
