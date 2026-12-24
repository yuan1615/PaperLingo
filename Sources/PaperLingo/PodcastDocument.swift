import AppKit
import PaperCore

struct PodcastDocument {
    struct Mark {
        let time: Double
        let range: NSRange
        let heading: NSRange?
    }
    let text: String
    let marks: [Mark]

    init(blocks: [PodcastBlock]) {
        let output = NSMutableString()
        var marks: [Mark] = []
        for block in blocks where !block.paragraphs.isEmpty {
            if output.length > 0 { output.append("\n") }
            let time = PodcastArticle.clock(block.start)
            let range = NSRange(location: output.length, length: time.utf16.count)
            output.append(time)
            var heading: NSRange?
            if let title = block.heading {
                output.append("    ")
                heading = NSRange(location: output.length, length: title.utf16.count)
                output.append(title)
            }
            output.append("\n")
            output.append(block.paragraphs.joined(separator: "\n"))
            marks.append(Mark(time: block.start, range: range, heading: heading))
        }
        text = output as String
        self.marks = marks
    }

    func applyStyle(to storage: NSTextStorage, size: CGFloat) {
        storage.beginEditing()
        for mark in marks {
            let color = NSColor(red: 0.17, green: 0.37, blue: 0.28, alpha: 1)
            let style = NSMutableParagraphStyle()
            style.paragraphSpacingBefore = mark.time == 0 ? 0 : 14
            style.paragraphSpacing = 12
            let titleEnd = NSMaxRange(mark.heading ?? mark.range)
            let header = NSRange(location: mark.range.location, length: titleEnd - mark.range.location)
            storage.addAttributes([.paragraphStyle: style, .foregroundColor: color], range: header)
            if let title = mark.heading {
                storage.addAttribute(.font, value: NSFont.systemFont(ofSize: size + 1, weight: .semibold), range: title)
            }
            storage.addAttributes([.link: "podcast-time:" + String(mark.time),
                                   .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)], range: mark.range)
        }
        storage.endEditing()
    }
}

struct PodcastJump: Equatable {
    let time: Double
    let token = UUID()
}
