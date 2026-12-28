import Foundation
import NaturalLanguage

/// The interval is in seconds on the original episode's playback timeline.
public struct PodcastSentence: Codable, Equatable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

public enum PodcastSentences {
    private static let titles: Set<String> = ["mr.", "mrs.", "ms.", "dr.", "prof.", "rev.", "sr.", "st.", "e.g.", "i.e."]
    private static let starters: Set<String> = [
        "I", "It", "He", "She", "We", "They", "You", "That", "This", "The", "There", "So", "And",
        "But", "Why", "How", "Where", "Who", "When", "What", "Do", "Is", "Can", "Are", "Yes", "No"
    ]

    // NLTokenizer often puts a boundary between a title and a name, or the
    // initials of a country and a capitalized noun, e.g. "the U.S. Senate".
    private static func joins(_ left: Substring, _ right: Substring) -> Bool {
        let tail = left.reversed().drop(while: \.isWhitespace).prefix(while: { !$0.isWhitespace })
        let word = String(tail.reversed()).trimmingCharacters(in: CharacterSet(charactersIn: "“‘\"'([{"))
        guard word.hasSuffix(".") else { return false }
        if titles.contains(word.lowercased()) { return true }
        let pieces = word.dropLast().split(separator: ".", omittingEmptySubsequences: false)
        guard !pieces.isEmpty, pieces.allSatisfy({ $0.count == 1 && $0.first?.isUppercase == true }) else { return false }
        let next = right.drop(while: \.isWhitespace).prefix(while: \.isLetter)
        return !next.isEmpty && !starters.contains(String(next))
    }

    /// Slice the original string at boundaries so even punctuation and emoji
    /// outside a tokenizer range survive. A line break can signal a new speaker.
    public static func split(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let source = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !source.isEmpty else { continue }
            tokenizer.string = source
            var start = source.startIndex
            func append(upTo end: String.Index) {
                let sentence = source[start..<end].trimmingCharacters(in: .whitespacesAndNewlines)
                if !sentence.isEmpty { result.append(sentence) }
                start = end
            }
            tokenizer.enumerateTokens(in: start..<source.endIndex) { range, _ in
                var boundary = range.lowerBound
                guard boundary > start else { return true }
                let previous = source.index(before: boundary)
                if "“‘「『".contains(source[previous]) { boundary = previous }
                if boundary > start && !joins(source[start..<boundary], source[boundary...]) {
                    append(upTo: boundary)
                }
                return true
            }
            append(upTo: source.endIndex)
        }
        return result
    }

    /// A temporary fallback for text that does not have acoustic alignment yet.
    /// Weight by spoken words, counting unspaced Chinese characters individually.
    public static func estimate(_ texts: [String], start: Double, end: Double) -> [PodcastSentence] {
        guard start.isFinite, end.isFinite, start >= 0, end > start, !texts.isEmpty else { return [] }
        let weights = texts.map { text -> Double in
            let words = text.split(whereSeparator: \.isWhitespace)
            return words.reduce(0.0) { sum, word in
                let han = word.unicodeScalars.filter { (0x3400...0x9fff).contains($0.value) }.count
                return sum + max(1, Double(han) * 0.6, Double(word.count) / 9)
            }
        }
        guard weights.allSatisfy({ $0 > 0 }) else { return [] }
        let total = weights.reduce(0, +)
        var elapsed = 0.0, cursor = start
        var result: [PodcastSentence] = []
        for (index, text) in texts.enumerated() {
            elapsed += weights[index]
            let next = index == texts.count - 1 ? end : start + (end - start) * (elapsed / total)
            guard next > cursor, next <= end else { return [] }
            result.append(PodcastSentence(start: cursor, end: next, text: text))
            cursor = next
        }
        return result
    }

    public static func validated(_ cues: [PodcastSentence], texts: [String], start: Double, end: Double) -> Bool {
        guard start.isFinite, end.isFinite, start >= 0, end > start, texts.count == cues.count else { return false }
        var previous = start
        for (cue, expected) in zip(cues, texts) {
            guard cue.text == expected, expected.contains(where: { !$0.isWhitespace }),
                  cue.start.isFinite, cue.end.isFinite, cue.start >= 0, cue.end > cue.start,
                  cue.start >= previous, cue.end <= end else { return false }
            previous = cue.end
        }
        return true
    }
}
