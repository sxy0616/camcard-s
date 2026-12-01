import XCTest
@testable import camcard_s

/// `RecognitionStatus` 与“待识别”名片语义的单元测试。
final class BusinessCardStatusTests: XCTestCase {

    /// 未显式指定状态时，默认视为已识别。
    func testDefaultStatusIsRecognized() {
        XCTAssertEqual(BusinessCard(name: "陈大卫").recognitionStatus, .recognized)
    }

    /// 扫描保存的名片显式标记为待识别，且字段为空。
    func testScannedCardIsPendingWithEmptyFields() {
        let card = BusinessCard(originalImagePath: "/tmp/scan.jpg", recognitionStatus: .pending)
        XCTAssertEqual(card.recognitionStatus, .pending)
        XCTAssertNil(card.name)
        XCTAssertNil(card.company)
    }

    /// 待识别名片仍正常进入列表，并可被搜索/更新。
    func testPendingCardEntersListAndCanBeUpdatedToRecognized() throws {
        let store = CardStore()
        var card = try store.add(BusinessCard(originalImagePath: "/tmp/scan.jpg", recognitionStatus: .pending))

        // 关键词为空时返回全部，待识别名片不丢失。
        XCTAssertEqual(store.search(keyword: "").count, 1)
        XCTAssertEqual(store.cards.first?.recognitionStatus, .pending)

        // 模拟后续识别 + 人工校正：填入字段并改为已识别。
        card.name = "陈大卫"
        card.company = "ABC 科技"
        card.recognitionStatus = .recognized
        try store.update(card)

        XCTAssertEqual(store.cards.first?.recognitionStatus, .recognized)
        XCTAssertEqual(store.search(keyword: "陈大卫").count, 1)
    }
}
