import AppKit
import PaperCore

struct PodcastDocument: Sendable {
    struct Mark: Equatable, Sendable {
        let time: Double
        let end: Double?   // Nil for a chapter that has not been aligned yet.
        let range: NSRange
        let heading: NSRange?
        let body: NSRange
    }
    let text: String
    let marks: [Mark]

    init(blocks: [PodcastBlock]) {
        let output = NSMutableString()
        var marks: [Mark] = []
        func append(_ value: String) -> NSRange {
            let start = output.length
            output.append(value)
            return NSRange(location: start, length: output.length - start)
        }
        for block in blocks {
            if block.sentences.isEmpty {
                guard !block.paragraphs.isEmpty else { continue }
                if output.length > 0 { output.append("\n") }
                let clock = append(PodcastArticle.clock(block.start))
                let heading = block.heading.map { title in
                    output.append("    ")
                    return append(title)
                }
                output.append("\n")
                let body = append(block.paragraphs.joined(separator: "\n"))
                marks.append(Mark(time: block.start, end: nil, range: clock, heading: heading, body: body))
                continue
            }
            for (index, sentence) in block.sentences.enumerated() {
                if output.length > 0 { output.append("\n") }
                var heading: NSRange?
                if index == 0, let title = block.heading {
                    heading = append(title)
                    output.append("\n")
                }
                let clock = append(PodcastArticle.clock(sentence.start))
                output.append("\t")
                let body = append(sentence.text)
                marks.append(Mark(time: sentence.start, end: sentence.end, range: clock, heading: heading, body: body))
            }
        }
        text = output as String
        self.marks = marks
    }

    // The playback clock ticks many times per sentence. Only compare time values here.
    func index(at seconds: Double) -> Int? {
        var low = 0, high = marks.count
        while low < high {
            let mid = low + (high - low) / 2
            if marks[mid].time <= seconds { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : low - 1
    }

    // A background alignment pass can turn 9:59 into 10:00, shifting every
    // subsequent UTF-16 offset. Only locate the two selection endpoints.
    func restoring(_ range: NSRange, from old: PodcastDocument) -> NSRange? {
        guard range.location != NSNotFound, marks.count >= old.marks.count else { return nil }
        func offset(_ position: Int) -> Int? {
            var low = 0, high = old.marks.count
            while low < high {
                let mid = low + (high - low) / 2
                if NSMaxRange(old.marks[mid].body) < position { low = mid + 1 } else { high = mid }
            }
            guard low < old.marks.count else { return nil }
            let before = old.marks[low], after = marks[low]
            if position >= before.body.location {
                let delta = position - before.body.location
                return delta <= after.body.length ? after.body.location + delta : nil
            }
            if let a = before.heading, let b = after.heading, position >= a.location, position <= NSMaxRange(a) {
                return b.location + min(position - a.location, b.length)
            }
            return after.range.location + min(max(position - before.range.location, 0), after.range.length)
        }
        guard let start = offset(range.location), let end = offset(NSMaxRange(range)), end >= start else { return nil }
        return NSRange(location: start, length: end - start)
    }

    // The visual time column and chapter labels must not become part of a lookup,
    // including when the selection crosses several lines of the transcript.
    func selection(_ range: NSRange) -> (text: String, context: String, page: Int)? {
        let source = text as NSString
        var words: [String] = [], contexts: [String] = []
        var start: Double?
        for mark in marks {
            let part = NSIntersectionRange(mark.body, range)
            guard part.length > 0 else { continue }
            let fragment = source.substring(with: part).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !fragment.isEmpty else { continue }
            if start == nil { start = mark.time }
            words.append(fragment)
            let body = source.substring(with: mark.body)
            if mark.end != nil {
                contexts.append(body)
            } else {
                let local = NSRange(location: part.location - mark.body.location, length: part.length)
                contexts.append(TextTools.context(in: body, range: local))
            }
        }
        if let start {
            return (words.joined(separator: " "), contexts.joined(separator: " "), Int(start))
        }
        for mark in marks {
            guard let heading = mark.heading else { continue }
            let part = NSIntersectionRange(heading, range)
            if part.length > 0 {
                return (source.substring(with: part), source.substring(with: heading), Int(mark.time))
            }
        }
        return nil
    }

    func applyStyle(to storage: NSTextStorage, size: CGFloat) {
        let green = NSColor(red: 0.17, green: 0.37, blue: 0.28, alpha: 1)
        let clockFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        // A fixed time column keeps wrapped lines in place as longer times arrive.
        let gutter: CGFloat = 74
        let row = NSMutableParagraphStyle()
        row.tabStops = [NSTextTab(textAlignment: .left, location: gutter)]
        row.headIndent = gutter
        row.lineSpacing = 5
        row.paragraphSpacing = 12
        let titleStyle = NSMutableParagraphStyle()
        titleStyle.paragraphSpacingBefore = 14
        titleStyle.paragraphSpacing = 12
        storage.beginEditing()
        for mark in marks {
            let last = mark.end == nil ? mark.heading ?? mark.range : mark.body
            let line = NSRange(location: mark.range.location, length: NSMaxRange(last) - mark.range.location)
            storage.addAttribute(.paragraphStyle, value: mark.end == nil ? titleStyle : row, range: line)
            if let title = mark.heading {
                storage.addAttributes([.font: NSFont.systemFont(ofSize: size + 1, weight: .semibold),
                                       .paragraphStyle: titleStyle, .foregroundColor: green], range: title)
            }
            storage.addAttributes([.link: "podcast-time:" + String(mark.time),
                                   .foregroundColor: green, .font: clockFont], range: mark.range)
        }
        storage.endEditing()
    }
}

struct PodcastJump: Equatable {
    let time: Double
    let token = UUID()
}
