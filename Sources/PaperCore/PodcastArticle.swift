import Foundation
import NaturalLanguage

public struct PodcastPart: Codable, Equatable, Sendable, Identifiable {
    public let start: Double
    public let end: Double
    public let heading: String?
    public var transcript: String?
    // Optional to preserve older transcriptions verbatim. Times use the media
    // cuts, which can differ from the published chapter markers.
    public var sentences: [PodcastSentence]?
    public var id: Double { start }

    // Older saved episodes used the same timeline for navigation and transcription.
    private let cutStart: Double?
    private let cutEnd: Double?
    public var mediaStart: Double { cutStart ?? start }
    public var mediaEnd: Double { cutEnd ?? end }

    private enum CodingKeys: String, CodingKey {
        case start, end, heading, transcript, sentences
        case cutStart = "mediaStart"
        case cutEnd = "mediaEnd"
    }

    public init(start: Double, end: Double, heading: String?, transcript: String? = nil,
                mediaStart: Double? = nil, mediaEnd: Double? = nil) {
        self.start = start
        self.end = end
        self.heading = heading
        self.transcript = transcript
        self.cutStart = mediaStart
        self.cutEnd = mediaEnd
    }
}

public enum PodcastArticle {
    public static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < 1_000_000 else { return "0:00" }
        let value = Int(seconds)
        if value >= 3600 { return String(format: "%d:%02d:%02d", value / 3600, value / 60 % 60, value % 60) }
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    // Keep publisher markers for navigation. Both adjoining audio slices share one cut.
    public static func parts(description: String, duration: Double, breaks: [Double] = []) -> [PodcastPart] {
        guard duration.isFinite, duration > 0, duration <= 86_400 else { return [] }
        let chapters = chapterMarks(description: description, duration: duration)
        var marks: [(start: Double, heading: String?)] = []
        for (index, chapter) in chapters.enumerated() {
            marks.append(chapter)
            let end = index + 1 < chapters.count ? chapters[index + 1].start : duration
            let length = end - chapter.start
            let count = max(1, Int(ceil(length / 300)))
            for part in 1..<count {
                marks.append((chapter.start + length * Double(part) / Double(count), nil))
            }
        }
        marks.append((duration, nil))
        let pauses = breaks.filter { $0.isFinite && $0 > 0 && $0 < duration }.sorted()
        var cuts = marks.map(\.start)
        var cursor = 0
        for index in 1..<(marks.count - 1) {
            let target = marks[index].start
            let window = marks[index].heading == nil ? 15.0 : 5.0
            // Bound each window by its neighbours so nearby chapters never cross or share a cut.
            let lower = target - min(window, max(0, (target - marks[index - 1].start - 1) / 2))
            let upper = target + min(window, max(0, (marks[index + 1].start - target - 1) / 2))
            while cursor < pauses.count && pauses[cursor] < lower { cursor += 1 }
            var nearest = Double.infinity
            while cursor < pauses.count && pauses[cursor] <= upper {
                let distance = abs(pauses[cursor] - target)
                if distance < nearest {
                    cuts[index] = pauses[cursor]
                    nearest = distance
                }
                cursor += 1
            }
            if marks[index].heading == nil { marks[index].start = cuts[index] }
        }
        return (0..<(marks.count - 1)).map { index in
            PodcastPart(start: marks[index].start, end: marks[index + 1].start, heading: marks[index].heading,
                        mediaStart: cuts[index], mediaEnd: cuts[index + 1])
        }
    }

    private static func chapterMarks(description: String, duration: Double) -> [(start: Double, heading: String?)] {
        let isHTML = description.range(of: #"<[A-Za-z][^>]*>"#, options: .regularExpression) != nil
        let notes = isHTML ? HTMLReader.extract(description).1 : description
        let pattern = #"^\s*[•*-]?\s*[\(\[]?\s*((?:[0-9]{1,2}:)?[0-9]{1,3}:[0-9]{2})\s*[\)\]]?(?:\s*[-–—|:]\s*|\s+)(.{1,240})$"#
        let regex = try! NSRegularExpression(pattern: pattern)
        var chapters: [(start: Double, heading: String?)] = []
        for line in notes.components(separatedBy: .newlines) {
            let raw = line as NSString
            guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: raw.length)) else { continue }
            let numbers = raw.substring(with: match.range(at: 1)).split(separator: ":").compactMap { Int($0) }
            guard numbers.dropFirst().allSatisfy({ $0 < 60 }) else { continue }
            let start = Double(numbers.reduce(0) { $0 * 60 + $1 })
            guard start < duration, start >= (chapters.last?.start ?? -1) + 1 else { continue }
            let heading = raw.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespaces)
            if !heading.isEmpty { chapters.append((start, heading)) }
        }
        if chapters.first?.start != 0 { chapters.insert((0, nil), at: 0) }
        return chapters
    }

    // Preserve all spoken words. Reflow long turns at sentence boundaries only.
    public static func paragraphs(_ transcript: String) -> [String] {
        var result: [String] = []
        let tokenizer = NLTokenizer(unit: .sentence)
        for line in transcript.components(separatedBy: .newlines) {
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            tokenizer.string = text
            var start = text.startIndex
            var seenSentence = false
            tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
                if seenSentence && (text[start..<range.lowerBound].count >= 360 || text[start..<range.upperBound].count > 600) {
                    result.append(text[start..<range.lowerBound].trimmingCharacters(in: .whitespaces))
                    start = range.lowerBound
                }
                seenSentence = true
                return true
            }
            result.append(String(text[start...]))
        }
        return result
    }
}
