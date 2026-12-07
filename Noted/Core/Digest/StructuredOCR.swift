import CoreGraphics
import Foundation
import ImageIO
import Vision

/// One recognized line. `box` is normalized (0…1) with the origin at the TOP-left,
/// so `minY` near 0 is the top of the screenshot.
struct OCRLine: Equatable, Sendable {
    var text: String
    var box: CGRect
    /// True when Vision marked this line as a title (document API only).
    var isTitle = false
}

/// A paragraph-like group of consecutive lines.
struct OCRBlock: Equatable, Sendable {
    var lines: [OCRLine]

    var text: String { lines.map(\.text).joined(separator: "\n") }
    var box: CGRect { lines.dropFirst().reduce(lines.first?.box ?? .zero) { $0.union($1.box) } }
}

struct StructuredOCRResult: Sendable {
    enum Engine: String, Sendable { case document, text }
    let engine: Engine
    let blocks: [OCRBlock]
    let duration: TimeInterval

    var lines: [OCRLine] { blocks.flatMap(\.lines) }
}

/// Structured recognition for the image-digest spike (plan 20261104, Phase 01).
/// Not called from the main capture flow; `OCRService` stays the source of `item.ocrText`.
enum StructuredOCR {
    private static let preferredLanguages = ["vi", "en", "ja"]

    /// Language identifiers each Vision API reports on this device, e.g. "vi-VN".
    static func supportedLanguages() -> (text: [String], document: [String]) {
        (RecognizeTextRequest().supportedRecognitionLanguages.map(\.maximalIdentifier),
         RecognizeDocumentsRequest().supportedRecognitionLanguages.map(\.maximalIdentifier))
    }

    /// Decodes a bounded copy for recognition, like `OCRService`. The original file is never changed.
    static func boundedImage(at url: URL, maxPixelSize: Int = 2400) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary)
    }

    static func recognize(_ image: CGImage, engine: StructuredOCRResult.Engine) async throws -> StructuredOCRResult {
        let start = Date()
        let blocks: [OCRBlock]
        switch engine {
        case .text:
            var request = RecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            let languages = pick(from: request.supportedRecognitionLanguages)
            if !languages.isEmpty { request.recognitionLanguages = languages }
            let observations = try await request.perform(on: image)
            blocks = groupLines(observations.compactMap(line(from:)))
        case .document:
            var request = RecognizeDocumentsRequest()
            request.textRecognitionOptions.useLanguageCorrection = true
            request.textRecognitionOptions.automaticallyDetectLanguage = true
            let languages = pick(from: request.supportedRecognitionLanguages)
            if !languages.isEmpty { request.textRecognitionOptions.recognitionLanguages = languages }
            let documents = try await request.perform(on: image)
            blocks = documents.flatMap { document in
                document.document.paragraphs.compactMap { paragraph -> OCRBlock? in
                    let lines = paragraph.lines.compactMap(line(from:))
                    return lines.isEmpty ? nil : OCRBlock(lines: lines)
                }
            }
            .sorted { $0.box.minY < $1.box.minY }
        }
        try Task.checkCancellation()
        return StructuredOCRResult(engine: engine, blocks: blocks, duration: Date().timeIntervalSince(start))
    }

    /// Groups lines (any order) into blocks: a new block starts when the vertical gap to the
    /// previous line is larger than `gapFactor` × the median line height, or the left edges differ
    /// a lot (chat bubbles on opposite sides).
    static func groupLines(_ lines: [OCRLine], gapFactor: CGFloat = 0.8) -> [OCRBlock] {
        let sorted = lines.sorted { $0.box.minY == $1.box.minY ? $0.box.minX < $1.box.minX : $0.box.minY < $1.box.minY }
        guard !sorted.isEmpty else { return [] }
        let heights = sorted.map(\.box.height).sorted()
        let median = heights[heights.count / 2]
        var blocks: [OCRBlock] = []
        var current: [OCRLine] = []
        for line in sorted {
            if let last = current.last {
                let gap = line.box.minY - last.box.maxY
                let shifted = abs(line.box.minX - last.box.minX) > 0.15
                if gap > median * gapFactor || shifted {
                    blocks.append(OCRBlock(lines: current))
                    current = []
                }
            }
            current.append(line)
        }
        blocks.append(OCRBlock(lines: current))
        return blocks
    }

    private static func pick(from supported: [Locale.Language]) -> [Locale.Language] {
        preferredLanguages.compactMap { prefix in
            supported.first { $0.languageCode?.identifier == prefix }
        }
    }

    private static func line(from observation: RecognizedTextObservation) -> OCRLine? {
        guard let text = observation.topCandidates(1).first?.string,
              !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let r = observation.boundingBox.cgRect // lower-left origin
        return OCRLine(text: text, box: CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height),
                       isTitle: observation.isTitle)
    }
}
