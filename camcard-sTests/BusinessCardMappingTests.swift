import XCTest
@testable import camcard_s

/// `ContactFields` → `BusinessCard` 便捷初始化的映射测试。
///
/// 验证“人工校正后的字段”被正确写入名片、空字段保持 `nil`、状态置为已识别。
final class BusinessCardMappingTests: XCTestCase {

    /// 全字段映射正确，状态为已识别，OCR 原文保留。
    func testFullMapping() {
        let fields = ContactFields(
            name: "David Chen",
            company: "ABC Technologies",
            jobTitle: "Technical Director",
            mobile: "+1-415-555-0132",
            phone: "+1-415-555-0100",
            email: "david.chen@example.com",
            website: "www.example.com",
            address: "1 Market St, SF"
        )

        let card = BusinessCard(
            imagePath: "/tmp/scan.jpg",
            rawText: "David Chen\n...",
            fields: fields
        )

        XCTAssertEqual(card.name, "David Chen")
        XCTAssertEqual(card.company, "ABC Technologies")
        XCTAssertEqual(card.jobTitle, "Technical Director")
        XCTAssertEqual(card.mobile, "+1-415-555-0132")
        XCTAssertEqual(card.phone, "+1-415-555-0100")
        XCTAssertEqual(card.email, "david.chen@example.com")
        XCTAssertEqual(card.website, "www.example.com")
        XCTAssertEqual(card.address, "1 Market St, SF")
        XCTAssertEqual(card.originalImagePath, "/tmp/scan.jpg")
        XCTAssertEqual(card.ocrRawText, "David Chen\n...")
        XCTAssertEqual(card.recognitionStatus, .recognized)
    }

    /// 空字段保持 `nil`，不臆造。
    func testEmptyFieldsStayNil() {
        let card = BusinessCard(
            imagePath: nil,
            rawText: nil,
            fields: ContactFields(name: "李明")
        )

        XCTAssertEqual(card.name, "李明")
        XCTAssertNil(card.company)
        XCTAssertNil(card.jobTitle)
        XCTAssertNil(card.mobile)
        XCTAssertNil(card.phone)
        XCTAssertNil(card.email)
        XCTAssertNil(card.website)
        XCTAssertNil(card.address)
        XCTAssertNil(card.ocrRawText)
        XCTAssertEqual(card.recognitionStatus, .recognized)
    }

    /// 校正保存的名片应能进入数据层并被搜索到。
    func testMappedCardEntersStoreAndIsSearchable() throws {
        let store = CardStore()
        try store.add(
            BusinessCard(
                imagePath: nil,
                rawText: nil,
                fields: ContactFields(name: "陈大卫", company: "ABC 科技")
            )
        )

        XCTAssertEqual(store.cards.count, 1)
        XCTAssertEqual(store.search(keyword: "大卫").count, 1)
        XCTAssertEqual(store.search(keyword: "ABC").count, 1)
    }
}