import XCTest
import UIKit
@testable import camcard_s

/// OCR 服务单元测试：阅读顺序拼接（纯函数）与端上 Vision 识别的冒烟测试。
final class OCRServiceTests: XCTestCase {

    // MARK: - 阅读顺序拼接

    /// 应先按行自上而下、行内自左而右拼接。Vision 坐标原点在左下，midY 越大越靠上。
    func testReadingOrderJoinsTopToBottomLeftToRight() {
        let items: [(text: String, boundingBox: CGRect)] = [
            ("World", CGRect(x: 0.5, y: 0.8, width: 0.3, height: 0.1)),
            ("Bottom", CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.1)),
            ("Hello", CGRect(x: 0.1, y: 0.8, width: 0.3, height: 0.1))
        ]

        let text = VisionOCRService.readingOrderText(from: items)

        XCTAssertEqual(text, "Hello World\nBottom")
    }

    /// 空输入返回空字符串。
    func testReadingOrderEmptyInputReturnsEmptyString() {
        XCTAssertEqual(VisionOCRService.readingOrderText(from: []), "")
    }

    /// 同一行内按横坐标排序，不受输入顺序影响。
    func testReadingOrderSortsWithinLine() {
        let items: [(text: String, boundingBox: CGRect)] = [
            ("Third", CGRect(x: 0.6, y: 0.5, width: 0.2, height: 0.06)),
            ("First", CGRect(x: 0.1, y: 0.5, width: 0.2, height: 0.06)),
            ("Second", CGRect(x: 0.35, y: 0.5, width: 0.2, height: 0.06))
        ]

        XCTAssertEqual(VisionOCRService.readingOrderText(from: items), "First Second Third")
    }

    // MARK: - 端上识别冒烟测试

    /// 对渲染出的清晰文字图片执行 Vision OCR，应识别出预期文本。
    func testVisionRecognizesRenderedText() async throws {
        let image = renderText("David Chen")
        let service = VisionOCRService()

        let text = try await service.recognizeText(in: image)

        XCTAssertTrue(
            text.lowercased().contains("david"),
            "应识别出渲染的文字，实际得到：\(text)"
        )
    }

    /// 纯色空白图片不应抛错，且应返回空文本。
    func testVisionOnBlankImageReturnsEmptyText() async throws {
        let size = CGSize(width: 200, height: 200)
        let blank = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }

        let text = try await VisionOCRService().recognizeText(in: blank)
        XCTAssertTrue(text.isEmpty, "空白图片不应识别出文字，实际得到：\(text)")
    }

    // MARK: - 保存链路

    /// 扫描保存的名片应保留 OCR 原始文本，且仍为待识别状态。
    func testSavedCardKeepsRawText() throws {
        let store = CardStore()
        let rawText = "David Chen\nABC University"
        let card = try store.add(
            BusinessCard(
                originalImagePath: "/tmp/scan.jpg",
                ocrRawText: rawText,
                recognitionStatus: .pending
            )
        )

        XCTAssertEqual(store.cards.first?.ocrRawText, rawText)
        XCTAssertEqual(store.cards.first?.id, card.id)
        XCTAssertEqual(store.cards.first?.recognitionStatus, .pending)
    }

    // MARK: - 辅助

    private func renderText(_ string: String) -> UIImage {
        let size = CGSize(width: 600, height: 200)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 56, weight: .regular),
                .foregroundColor: UIColor.black
            ]
            string.draw(at: CGPoint(x: 30, y: 70), withAttributes: attributes)
        }
    }
}
