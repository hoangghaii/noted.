import CoreGraphics
import Foundation

/// Removes screenshot noise using only normalized positions and generic text shape,
/// never the content of a specific app.
enum OCRCleaner {
    /// Top band holding the status bar (clock, battery %, carrier).
    static let statusBarBand: CGFloat = 0.06
    /// Bottom band holding a tab bar / home indicator area.
    static let bottomBarBand: CGFloat = 0.07

    /// Short text sitting in the status bar or bottom tab bar.
    static func isChrome(_ line: OCRLine) -> Bool {
        let length = line.text.trimmingCharacters(in: .whitespaces).count
        if line.box.maxY <= statusBarBand && length <= 16 { return true }
        if line.box.minY >= 1 - bottomBarBand && length <= 16 { return true }
        return false
    }

    /// No letters at all: icons read as symbols, counters, lone numbers, timestamps.
    static func isSymbolOrNumberOnly(_ text: String) -> Bool {
        !text.unicodeScalars.contains { CharacterSet.letters.contains($0) }
    }

    static func clean(_ blocks: [OCRBlock]) -> [OCRBlock] {
        var seen = Set<String>()
        return blocks.compactMap { block in
            let kept = block.lines.filter { line in
                guard !isChrome(line), !isSymbolOrNumberOnly(line.text) else { return false }
                let key = line.text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
                return seen.insert(key).inserted
            }
            return kept.isEmpty ? nil : OCRBlock(lines: joinBrokenLines(kept))
        }
    }

    /// Joins a line into the previous one when the sentence clearly continues:
    /// the previous line has no closing punctuation and the next starts in lowercase.
    static func joinBrokenLines(_ lines: [OCRLine]) -> [OCRLine] {
        var result: [OCRLine] = []
        for line in lines {
            if var last = result.last,
               let end = last.text.trimmingCharacters(in: .whitespaces).last,
               !".!?:;…\"”)".contains(end),
               let first = line.text.trimmingCharacters(in: .whitespaces).first,
               first.isLowercase {
                last.text = last.text.trimmingCharacters(in: .whitespaces) + " " + line.text.trimmingCharacters(in: .whitespaces)
                last.box = last.box.union(line.box)
                result[result.count - 1] = last
            } else {
                result.append(line)
            }
        }
        return result
    }
}
