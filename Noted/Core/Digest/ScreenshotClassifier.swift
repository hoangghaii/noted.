import CoreGraphics
import Foundation

enum ScreenshotKind: String, Codable, CaseIterable, Sendable {
    case article, chat, jobPosting, other
}

struct ScreenshotClassification: Equatable, Sendable {
    let kind: ScreenshotKind
    /// 0…1, rule-based; not a calibrated probability.
    let confidence: Double
}

/// Rule-based classifier (no model). Ambiguous input is `other`; it never guesses.
enum ScreenshotClassifier {
    /// Each group is one concept; ≥2 different groups must match. Matched without diacritics.
    static let jobKeywordGroups: [[String]] = [
        ["tuyen dung", "tuyen", "hiring", "we are hiring", "recruit"],
        ["vi tri", "position", "role"],
        ["muc luong", "luong", "salary", "thu nhap", "upto", "up to"],
        ["kinh nghiem", "experience", "years of"],
        ["yeu cau", "requirement", "requirements"],
        ["quyen loi", "phuc loi", "benefit", "benefits"],
        ["jd", "job description", "mo ta cong viec"],
        ["apply", "ung tuyen", "nop cv", "gui cv", "cv ve", "han nop", "deadline"],
    ]

    static func classify(_ blocks: [OCRBlock]) -> ScreenshotClassification {
        let content = blocks.map { OCRBlock(lines: $0.lines.filter { !OCRCleaner.isChrome($0) }) }
            .filter { !$0.lines.isEmpty }
        let lines = content.flatMap(\.lines)
        guard !lines.isEmpty else { return .init(kind: .other, confidence: 0) }

        let job = jobScore(lines.map(\.text).joined(separator: "\n"))
        let chat = chatScore(lines)
        let article = articleScore(content)

        if job >= 2 { return .init(kind: .jobPosting, confidence: min(1, Double(job) / 4)) }
        let isChat = chat >= 0.5, isArticle = article >= 0.5
        if isChat && !isArticle { return .init(kind: .chat, confidence: chat) }
        if isArticle && !isChat { return .init(kind: .article, confidence: article) }
        return .init(kind: .other, confidence: 0)
    }

    /// Number of distinct keyword groups found.
    static func jobScore(_ text: String) -> Int {
        let folded = " " + fold(text) + " "
        return jobKeywordGroups.filter { group in
            group.contains { folded.contains(" \($0) ") }
        }.count
    }

    /// Short lines alternating between a left and a right column, plus short timestamps.
    static func chatScore(_ lines: [OCRLine]) -> Double {
        let sides: [Int] = lines.compactMap { line in
            if line.box.minX < 0.2 && line.box.maxX < 0.75 { return -1 }
            if line.box.maxX > 0.8 && line.box.minX > 0.25 { return 1 }
            return nil
        }
        let left = sides.filter { $0 < 0 }.count, right = sides.filter { $0 > 0 }.count
        let switches = zip(sides, sides.dropFirst()).filter { $0 != $1 }.count
        guard left >= 2, right >= 2, switches >= 2 else { return 0 }
        let shortCount = lines.filter { $0.text.count <= 60 }.count
        let shortRatio = Double(shortCount) / Double(lines.count)
        let timestamps = lines.filter(hasTimestamp).count
        var score = 0.4 + min(0.3, Double(switches) * 0.05)
        if shortRatio >= 0.7 { score += 0.2 }
        if timestamps >= 1 { score += 0.1 }
        return min(1, score)
    }

    /// Share of text in long, multi-sentence blocks, with a bonus for a title block on top.
    static func articleScore(_ blocks: [OCRBlock]) -> Double {
        let total = blocks.reduce(0) { $0 + $1.text.count }
        guard total >= 200 else { return 0 }
        let prose = blocks.filter { block in
            let text = block.lines.map(\.text).joined(separator: " ")
            return text.count >= 120 || sentenceCount(text) >= 2 && text.count >= 60
        }
        let proseChars = prose.reduce(0) { $0 + $1.text.count }
        let share = Double(proseChars) / Double(total)
        guard share >= 0.5, prose.count >= 2 || proseChars >= 300 else { return 0 }
        var score = 0.5 + (share - 0.5)
        if hasTitle(blocks) { score += 0.15 }
        return min(1, score)
    }

    private static func hasTimestamp(_ line: OCRLine) -> Bool {
        line.text.range(of: #"(^|\s)\d{1,2}:\d{2}($|\s)"#, options: .regularExpression) != nil
    }

    static func sentenceCount(_ text: String) -> Int {
        text.split(whereSeparator: { ".!?…".contains($0) })
            .filter { $0.trimmingCharacters(in: .whitespaces).count >= 15 }.count
    }

    private static func hasTitle(_ blocks: [OCRBlock]) -> Bool {
        guard let first = blocks.first?.lines.first else { return false }
        if first.isTitle { return true }
        let heights = blocks.flatMap(\.lines).map(\.box.height).sorted()
        return first.box.height > heights[heights.count / 2] * 1.3
    }

    static func fold(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi"))
            .replacingOccurrences(of: "đ", with: "d")
        return folded.map { $0.isLetter || $0.isNumber ? $0 : " " }
            .reduce(into: "") { $0.append($1) }
            .split(separator: " ").joined(separator: " ")
    }
}
