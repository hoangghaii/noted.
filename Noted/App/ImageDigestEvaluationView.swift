#if DEBUG
import Foundation
import SwiftUI
import UIKit

/// Image-digest Phase 01: compare the two Vision APIs on the user's own images and judge the classifier.
/// Recognized text stays on screen only; the exported file holds item IDs, timings, counts and labels.
enum DiacriticGrade: String, Codable, CaseIterable {
    case good, minorLoss, broken

    var label: String {
        switch self {
        case .good: "Tốt"
        case .minorLoss: "Mất dấu ít"
        case .broken: "Hỏng"
        }
    }
}

struct ImageDigestEvaluation: Codable, Equatable {
    struct EngineRun: Codable, Equatable {
        var milliseconds: Int
        var blocks: Int
        var predicted: ScreenshotKind
        var grade: DiacriticGrade?
    }

    struct Entry: Codable, Equatable {
        var itemID: UUID
        var runs: [String: EngineRun] = [:]
        var trueKind: ScreenshotKind?
    }

    struct EngineSummary: Codable, Equatable {
        var measured: Int
        var p50Milliseconds: Int?
        var p95Milliseconds: Int?
        var good: Int
        var minorLoss: Int
        var broken: Int
        /// Correct predictions / images with a true kind.
        var classified: Int
        var correct: Int
        /// Mix-ups between two main kinds (article/chat/jobPosting), listed for the report.
        var mainKindConfusions: [String]
    }

    var schemaVersion = 1
    var measuredAt: Date?
    var languages: [String: Bool] = [:]
    var entries: [UUID: Entry] = [:]

    static func fileURL(for libraryRoot: URL) -> URL {
        libraryRoot.deletingLastPathComponent()
            .appendingPathComponent("IntelligenceEvaluation", isDirectory: true)
            .appendingPathComponent("image-digest-eval.json")
    }

    func summary(for engine: StructuredOCRResult.Engine) -> EngineSummary {
        let runs = entries.values.compactMap { entry in entry.runs[engine.rawValue].map { (entry, $0) } }
        let times = runs.map(\.1.milliseconds).sorted()
        func percentile(_ p: Double) -> Int? {
            times.isEmpty ? nil : times[min(times.count - 1, Int((Double(times.count) * p).rounded(.up)) - 1)]
        }
        let labeled = runs.filter { $0.0.trueKind != nil }
        let main: Set<ScreenshotKind> = [.article, .chat, .jobPosting]
        let confusions = labeled.compactMap { entry, run -> String? in
            guard let truth = entry.trueKind, truth != run.predicted,
                  main.contains(truth), main.contains(run.predicted) else { return nil }
            return "\(truth.rawValue)→\(run.predicted.rawValue)"
        }.sorted()
        return EngineSummary(
            measured: runs.count, p50Milliseconds: percentile(0.5), p95Milliseconds: percentile(0.95),
            good: runs.filter { $0.1.grade == .good }.count,
            minorLoss: runs.filter { $0.1.grade == .minorLoss }.count,
            broken: runs.filter { $0.1.grade == .broken }.count,
            classified: labeled.count,
            correct: labeled.filter { $0.0.trueKind == $0.1.predicted }.count,
            mainKindConfusions: confusions)
    }

    static func load(from url: URL) throws -> ImageDigestEvaluation {
        guard FileManager.default.fileExists(atPath: url.path) else { return ImageDigestEvaluation() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(ImageDigestEvaluation.self, from: Data(contentsOf: url))
        guard file.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
        return file
    }

    func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}

struct ImageDigestEvaluationView: View {
    let store: LibraryStore
    @State private var evaluation = ImageDigestEvaluation()
    /// Cleaned text per item and engine, in memory only.
    @State private var texts: [UUID: [String: String]] = [:]
    @State private var progress: (done: Int, total: Int)?
    @State private var error: String?
    /// False when an existing file could not be read; saving would overwrite earlier judgments.
    @State private var readable = true

    private let engines: [StructuredOCRResult.Engine] = [.text, .document]
    private var url: URL { ImageDigestEvaluation.fileURL(for: store.root) }
    private var images: [Item] {
        store.items.filter { $0.trashedAt == nil && $0.kind == "image" && !$0.attachments.isEmpty }
            .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Ảnh", value: "\(images.count)")
                LabeledContent("Có vi", value: evaluation.languages.isEmpty ? "chưa đo"
                               : engines.map { "\($0.rawValue): \(evaluation.languages[$0.rawValue] == true ? "có" : "không")" }.joined(separator: " · "))
                Button("Chạy cả hai API trên mọi ảnh") { Task { await measure() } }
                    .disabled(progress != nil || images.isEmpty || !readable)
                    .accessibilityIdentifier("imageDigestMeasure")
                if let progress {
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) {
                        Text("Đang nhận dạng \(progress.done)/\(progress.total)…")
                    }
                }
                ForEach(engines, id: \.self) { engine in
                    let s = evaluation.summary(for: engine)
                    LabeledContent(engine.rawValue, value: Self.describe(s)).font(.footnote)
                }
                if FileManager.default.fileExists(atPath: url.path) {
                    ShareLink(item: url) { Label("Xuất image-digest-eval.json", systemImage: "square.and.arrow.up") }
                        .accessibilityIdentifier("imageDigestExport")
                }
                if let error { Text(error).foregroundStyle(.red).font(.footnote) }
            } footer: {
                Text("Text nhận dạng chỉ hiện trên máy tới khi đóng màn này. File chỉ có ID mục, thời gian, số khối và nhãn bạn chọn.")
            }

            ForEach(images, id: \.id) { item in
                Section(item.displayTitle) {
                    if let attachment = item.attachments.first,
                       let cg = StructuredOCR.boundedImage(at: store.attachmentURL(attachment), maxPixelSize: 512) {
                        Image(uiImage: UIImage(cgImage: cg)).resizable().scaledToFit().frame(maxHeight: 220)
                    }
                    Picker("Loại đúng", selection: trueKind(item.id)) {
                        Text("Chưa gán").tag(ScreenshotKind?.none)
                        ForEach(ScreenshotKind.allCases, id: \.self) { Text($0.rawValue).tag(ScreenshotKind?.some($0)) }
                    }
                    .accessibilityIdentifier("imageDigestTrueKind")
                    ForEach(engines, id: \.self) { engine in
                        if let run = evaluation.entries[item.id]?.runs[engine.rawValue] {
                            Text("\(engine.rawValue) · \(run.milliseconds) ms · \(run.blocks) khối · đoán \(run.predicted.rawValue)")
                                .font(.caption).foregroundStyle(.secondary)
                            if let text = texts[item.id]?[engine.rawValue] {
                                Text(text).font(.caption2).lineLimit(12)
                            }
                            Picker("Dấu tiếng Việt (\(engine.rawValue))", selection: grade(item.id, engine)) {
                                Text("Chưa chấm").tag(DiacriticGrade?.none)
                                ForEach(DiacriticGrade.allCases, id: \.self) { Text($0.label).tag(DiacriticGrade?.some($0)) }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Đánh giá tóm tắt ảnh")
        .task { load() }
    }

    private static func describe(_ s: ImageDigestEvaluation.EngineSummary) -> String {
        var parts = ["\(s.measured) ảnh"]
        if let p50 = s.p50Milliseconds, let p95 = s.p95Milliseconds { parts.append("p50 \(p50) · p95 \(p95) ms") }
        parts.append("dấu \(s.good)/\(s.minorLoss)/\(s.broken)")
        if s.classified > 0 { parts.append("phân loại \(s.correct)/\(s.classified)") }
        return parts.joined(separator: " · ")
    }

    private func load() {
        do {
            evaluation = try ImageDigestEvaluation.load(from: url)
        } catch {
            readable = false
            self.error = "Không đọc được image-digest-eval.json; không ghi đè. \(error.localizedDescription)"
        }
    }

    private func persist() {
        guard readable else { return }
        do { try evaluation.save(to: url) } catch { self.error = "Không lưu được: \(error.localizedDescription)" }
    }

    private func measure() async {
        let languages = StructuredOCR.supportedLanguages()
        evaluation.languages = ["text": languages.text.contains { $0.hasPrefix("vi") },
                                "document": languages.document.contains { $0.hasPrefix("vi") }]
        let targets = images
        progress = (0, targets.count)
        for (offset, item) in targets.enumerated() {
            guard let attachment = item.attachments.first,
                  let image = StructuredOCR.boundedImage(at: store.attachmentURL(attachment)) else { continue }
            var entry = evaluation.entries[item.id] ?? .init(itemID: item.id)
            for engine in engines {
                do {
                    let result = try await StructuredOCR.recognize(image, engine: engine)
                    let cleaned = OCRCleaner.clean(result.blocks)
                    let previous = entry.runs[engine.rawValue]
                    entry.runs[engine.rawValue] = .init(
                        milliseconds: Int(result.duration * 1000), blocks: cleaned.count,
                        predicted: ScreenshotClassifier.classify(result.blocks).kind, grade: previous?.grade)
                    texts[item.id, default: [:]][engine.rawValue] = cleaned.map(\.text).joined(separator: "\n\n")
                } catch {
                    self.error = "\(engine.rawValue) lỗi ở một ảnh: \(error.localizedDescription)"
                }
            }
            evaluation.entries[item.id] = entry
            progress = (offset + 1, targets.count)
        }
        evaluation.measuredAt = Date()
        progress = nil
        persist()
    }

    private func trueKind(_ id: UUID) -> Binding<ScreenshotKind?> {
        Binding(get: { evaluation.entries[id]?.trueKind }, set: { value in
            evaluation.entries[id, default: .init(itemID: id)].trueKind = value
            persist()
        })
    }

    private func grade(_ id: UUID, _ engine: StructuredOCRResult.Engine) -> Binding<DiacriticGrade?> {
        Binding(get: { evaluation.entries[id]?.runs[engine.rawValue]?.grade }, set: { value in
            evaluation.entries[id]?.runs[engine.rawValue]?.grade = value
            persist()
        })
    }
}
#endif
