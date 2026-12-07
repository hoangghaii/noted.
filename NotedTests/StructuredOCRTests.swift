import XCTest
import UIKit
@testable import Noted

/// Synthetic fixtures only: layouts mimic screenshots, all text is invented.
final class StructuredOCRTests: XCTestCase {
    private func line(_ text: String, x: CGFloat, y: CGFloat, w: CGFloat = 0.6, h: CGFloat = 0.02) -> OCRLine {
        OCRLine(text: text, box: CGRect(x: x, y: y, width: w, height: h))
    }

    private func blocks(_ lines: [OCRLine]) -> [OCRBlock] { StructuredOCR.groupLines(lines) }

    // MARK: Grouping

    func testGroupLinesSplitsOnVerticalGapAndColumnShift() {
        let result = blocks([
            line("Dòng một của đoạn A", x: 0.05, y: 0.10),
            line("dòng hai của đoạn A", x: 0.05, y: 0.125),
            line("Đoạn B sau khoảng trống", x: 0.05, y: 0.20),
            line("Bong bóng bên phải", x: 0.55, y: 0.225, w: 0.4),
        ])
        XCTAssertEqual(result.map(\.lines.count), [2, 1, 1])
    }

    // MARK: Cleaner

    func testCleanerDropsStatusBarTabBarSymbolsAndDuplicates() {
        let raw = [OCRBlock(lines: [
            line("9:41", x: 0.05, y: 0.01, w: 0.1),
            line("87%", x: 0.85, y: 0.01, w: 0.1),
            line("Tiêu đề bài viết mẫu", x: 0.05, y: 0.10),
            line("••• 12", x: 0.05, y: 0.13, w: 0.1),
            line("Tiêu đề  bài viết mẫu", x: 0.05, y: 0.16),
            line("Trang chủ", x: 0.05, y: 0.95, w: 0.15),
        ])]
        let cleaned = OCRCleaner.clean(raw)
        XCTAssertEqual(cleaned.flatMap(\.lines).map(\.text), ["Tiêu đề bài viết mẫu"])
    }

    func testCleanerJoinsLineBrokenMidSentence() {
        let raw = [OCRBlock(lines: [
            line("Quán cà phê mới mở ở quận một có", x: 0.05, y: 0.30),
            line("không gian yên tĩnh và giá hợp lý.", x: 0.05, y: 0.325),
            line("Mở cửa từ bảy giờ sáng.", x: 0.05, y: 0.35),
        ])]
        let texts = OCRCleaner.clean(raw).flatMap(\.lines).map(\.text)
        XCTAssertEqual(texts, ["Quán cà phê mới mở ở quận một có không gian yên tĩnh và giá hợp lý.",
                               "Mở cửa từ bảy giờ sáng."])
    }

    // MARK: Classifier

    func testClassifiesChatFromAlternatingShortBubbles() {
        let lines = [
            line("9:41", x: 0.05, y: 0.01, w: 0.1),
            line("Tối nay đi ăn không?", x: 0.05, y: 0.20, w: 0.45),
            line("Ok, mấy giờ?", x: 0.6, y: 0.26, w: 0.35),
            line("Bảy giờ nhé", x: 0.05, y: 0.32, w: 0.3),
            line("20:15", x: 0.4, y: 0.36, w: 0.1),
            line("Được, hẹn ở quán cũ", x: 0.5, y: 0.40, w: 0.45),
        ]
        XCTAssertEqual(ScreenshotClassifier.classify(blocks(lines)).kind, .chat)
    }

    func testClassifiesJobPostingFromKeywordGroups() {
        let lines = [
            line("TUYỂN DỤNG LẬP TRÌNH VIÊN iOS", x: 0.05, y: 0.10),
            line("Mức lương: 25–35 triệu", x: 0.05, y: 0.15),
            line("Yêu cầu: 2 năm kinh nghiệm Swift", x: 0.05, y: 0.20),
            line("Gửi CV về địa chỉ email công ty", x: 0.05, y: 0.25),
        ]
        let result = ScreenshotClassifier.classify(blocks(lines))
        XCTAssertEqual(result.kind, .jobPosting)
        XCTAssertGreaterThanOrEqual(result.confidence, 0.5)
    }

    func testClassifiesArticleFromLongParagraphsWithTitle() {
        let paragraph = "Thành phố vừa khánh thành tuyến xe buýt điện đầu tiên nối trung tâm với sân bay. Mỗi chuyến cách nhau mười lăm phút và giá vé không đổi so với tuyến cũ."
        let lines = [
            line("Xe buýt điện ra sân bay", x: 0.05, y: 0.10, w: 0.8, h: 0.04),
            line(paragraph, x: 0.05, y: 0.20, w: 0.9),
            line(paragraph.replacingOccurrences(of: "Thành phố", with: "Sở giao thông"), x: 0.05, y: 0.30, w: 0.9),
        ]
        XCTAssertEqual(ScreenshotClassifier.classify(blocks(lines)).kind, .article)
    }

    func testAmbiguousShortTextIsOther() {
        let lines = [line("Mua sữa", x: 0.05, y: 0.2), line("Gọi điện cho mẹ", x: 0.05, y: 0.25)]
        XCTAssertEqual(ScreenshotClassifier.classify(blocks(lines)), .init(kind: .other, confidence: 0))
    }

    func testSingleJobKeywordIsNotEnough() {
        XCTAssertEqual(ScreenshotClassifier.jobScore("Tôi có nhiều kinh nghiệm nấu ăn"), 1)
    }

    // MARK: Evaluation report

    func testEvaluationSummaryCountsPercentilesAccuracyAndMainKindConfusions() throws {
        var evaluation = ImageDigestEvaluation()
        let kinds: [(ScreenshotKind?, ScreenshotKind)] = [(.chat, .chat), (.article, .chat), (.jobPosting, .other), (nil, .article)]
        for (offset, pair) in kinds.enumerated() {
            let id = UUID()
            evaluation.entries[id] = .init(itemID: id, runs: ["text": .init(milliseconds: (offset + 1) * 100, blocks: 3,
                                                                            predicted: pair.1, grade: offset == 0 ? .good : nil)],
                                           trueKind: pair.0)
        }
        let summary = evaluation.summary(for: .text)
        XCTAssertEqual(summary.measured, 4)
        XCTAssertEqual(summary.p50Milliseconds, 200)
        XCTAssertEqual(summary.p95Milliseconds, 400)
        XCTAssertEqual(summary.good, 1)
        XCTAssertEqual(summary.classified, 3)
        XCTAssertEqual(summary.correct, 1)
        XCTAssertEqual(summary.mainKindConfusions, ["article→chat"])
        XCTAssertEqual(evaluation.summary(for: .document).measured, 0)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("e.json")
        try evaluation.save(to: url)
        XCTAssertEqual(try ImageDigestEvaluation.load(from: url), evaluation)
    }

    // MARK: Vision on device (rendered synthetic image)

    func testBothEnginesRecognizeRenderedVietnameseArticle() async throws {
        let languages = StructuredOCR.supportedLanguages()
        let hasVi: ([String]) -> Bool = { $0.contains { $0.hasPrefix("vi") } }
        print("STRUCTURED_OCR_LANGUAGES text_vi=\(hasVi(languages.text)) document_vi=\(hasVi(languages.document))")
        print("STRUCTURED_OCR_LANGUAGES text=\(languages.text.joined(separator: ","))")
        print("STRUCTURED_OCR_LANGUAGES document=\(languages.document.joined(separator: ","))")

        let image = try XCTUnwrap(Self.renderArticle().cgImage)
        for engine in [StructuredOCRResult.Engine.text, .document] {
            let result = try await StructuredOCR.recognize(image, engine: engine)
            let folded = ScreenshotClassifier.fold(result.blocks.map(\.text).joined(separator: " "))
            print("STRUCTURED_OCR_RESULT engine=\(engine.rawValue) blocks=\(result.blocks.count) ms=\(Int(result.duration * 1000))")
            XCTAssertTrue(folded.contains("xe buyt dien"), "\(engine): \(folded)")
            XCTAssertGreaterThanOrEqual(result.blocks.count, 2, "\(engine) should keep paragraph structure")
        }
    }

    private static func renderArticle() -> UIImage {
        let size = CGSize(width: 1170 / 3, height: 2532 / 3)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let title: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 24), .foregroundColor: UIColor.black]
            let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 16), .foregroundColor: UIColor.black]
            ("Xe buýt điện ra sân bay" as NSString).draw(in: CGRect(x: 20, y: 80, width: size.width - 40, height: 70), withAttributes: title)
            ("Thành phố vừa khánh thành tuyến xe buýt điện đầu tiên nối trung tâm với sân bay. Mỗi chuyến cách nhau mười lăm phút." as NSString)
                .draw(in: CGRect(x: 20, y: 170, width: size.width - 40, height: 140), withAttributes: body)
            ("Giá vé không đổi so với tuyến cũ. Hành khách có thể thanh toán bằng thẻ hoặc điện thoại." as NSString)
                .draw(in: CGRect(x: 20, y: 340, width: size.width - 40, height: 140), withAttributes: body)
        }
    }
}
