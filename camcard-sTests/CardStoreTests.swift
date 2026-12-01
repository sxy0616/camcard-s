import XCTest
@testable import camcard_s

/// CardStore 数据层单元测试。
///
/// 覆盖：空列表、新增、更新、删除、按各字段部分匹配搜索、大小写与首尾空格、无结果、空字段安全。
final class CardStoreTests: XCTestCase {

    // MARK: - 测试辅助

    /// 构造一张固定 id 与时间戳的样本名片，便于断言。
    private func makeCard(
        id: UUID = UUID(),
        name: String? = "陈大卫",
        company: String? = "ABC 科技",
        jobTitle: String? = "技术总监",
        mobile: String? = "+86 138 0000 0001",
        phone: String? = "+86 21 6000 0001",
        email: String? = "david.chen@example.com",
        createdAt: Date = Date(timeIntervalSince1970: 1_762_000_000)
    ) -> BusinessCard {
        BusinessCard(
            id: id, name: name, company: company, jobTitle: jobTitle,
            mobile: mobile, phone: phone, email: email,
            createdAt: createdAt
        )
    }

    // MARK: - 1. 初始为空

    func testInitialCardsIsEmpty() {
        let store = CardStore()
        XCTAssertTrue(store.cards.isEmpty, "新建 CardStore 应不含任何名片")
        XCTAssertTrue(store.allCards.isEmpty)
        XCTAssertTrue(store.search(keyword: "任意").isEmpty)
    }

    // MARK: - 2. 新增后可被找到

    func testAddCardAppearsInList() throws {
        let store = CardStore()
        let card = makeCard(name: "张三")
        try store.add(card)
        XCTAssertEqual(store.cards.count, 1)
        XCTAssertEqual(store.cards.first?.id, card.id)
        XCTAssertEqual(store.search(keyword: "张三").count, 1)
    }

    // MARK: - 3. 更新后字段被正确获取

    func testUpdateCardPersistsFields() throws {
        let store = CardStore()
        let id = UUID()
        let original = makeCard(id: id, name: "李四", company: "旧公司")
        try store.add(original)
        var updated = original
        updated.company = "新公司"
        updated.jobTitle = "架构师"
        try store.update(updated)
        let fetched = store.cards.first { $0.id == id }
        XCTAssertEqual(fetched?.company, "新公司")
        XCTAssertEqual(fetched?.jobTitle, "架构师")
        XCTAssertEqual(fetched?.name, "李四")
    }

    // MARK: - 4. 删除后不再出现

    func testDeleteCardRemovedFromList() throws {
        let store = CardStore()
        let card = makeCard(name: "王五")
        try store.add(card)
        try store.delete(card)
        XCTAssertTrue(store.cards.isEmpty)
        XCTAssertTrue(store.search(keyword: "王五").isEmpty)
    }

    // MARK: - 5. 按姓名部分匹配

    func testSearchByPartialName() throws {
        let store = CardStore()
        try store.add(makeCard(name: "陈大卫"))
        try store.add(makeCard(name: "陈小明"))
        try store.add(makeCard(name: "李四"))
        // "陈" 应匹配两张
        XCTAssertEqual(store.search(keyword: "陈").count, 2)
        // "大卫" 仅匹配一张
        XCTAssertEqual(store.search(keyword: "大卫").count, 1)
        XCTAssertEqual(store.search(keyword: "大卫").first?.name, "陈大卫")
    }

    // MARK: - 6. 按公司与职位搜索

    func testSearchByCompanyAndJobTitle() throws {
        let store = CardStore()
        try store.add(makeCard(company: "ABC 科技", jobTitle: "技术总监"))
        try store.add(makeCard(company: "XYZ 咨询", jobTitle: "顾问"))
        XCTAssertEqual(store.search(keyword: "ABC").count, 1)
        XCTAssertEqual(store.search(keyword: "咨询").count, 1)
        XCTAssertEqual(store.search(keyword: "顾问").count, 1)
        // 公司或职位任一命中即可
        XCTAssertEqual(store.search(keyword: "技术").count, 1)
    }

    // MARK: - 7. 按手机、办公电话、邮箱搜索

    func testSearchByPhonesAndEmail() throws {
        let store = CardStore()
        try store.add(makeCard(
            mobile: "+86 138 0000 0001",
            phone: "+86 21 6000 0001",
            email: "david.chen@example.com"
        ))
        XCTAssertEqual(store.search(keyword: "138").count, 1)
        XCTAssertEqual(store.search(keyword: "6000").count, 1)
        XCTAssertEqual(store.search(keyword: "david.chen").count, 1)
        XCTAssertEqual(store.search(keyword: "example.com").count, 1)
    }

    // MARK: - 8. 大小写与首尾空格

    func testSearchCaseInsensitiveAndTrimmed() throws {
        let store = CardStore()
        try store.add(makeCard(name: "Jordan Lee", company: "Lee Consulting"))
        XCTAssertEqual(store.search(keyword: "JORDAN").count, 1)
        XCTAssertEqual(store.search(keyword: "jordan").count, 1)
        XCTAssertEqual(store.search(keyword: "  jordan  ").count, 1)
        XCTAssertEqual(store.search(keyword: "  LEE CONSULTING  ").count, 1)
    }

    // MARK: - 9. 无匹配结果

    func testSearchNoMatchReturnsEmpty() throws {
        let store = CardStore()
        try store.add(makeCard(name: "陈大卫"))
        let result = store.search(keyword: "不存在的关键词")
        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - 10. 空字段不崩溃、不错误匹配

    func testEmptyFieldsDoNotCrashOrMismatch() throws {
        let store = CardStore()
        // 几乎全空的极端名片
        let emptyCard = BusinessCard(id: UUID(), name: nil, company: nil, createdAt: Date())
        try store.add(emptyCard)
        // 关键词为空 -> 返回全部（含空名片），不崩溃
        XCTAssertEqual(store.search(keyword: "").count, 1)
        // 任意关键词 -> 空名片不命中
        XCTAssertTrue(store.search(keyword: "x").isEmpty)
        // 仅含空格的关键词视为空 -> 返回全部
        XCTAssertEqual(store.search(keyword: "   ").count, 1)
        // 部分字段为空字符串也不崩溃、不误匹配
        let blankCard = BusinessCard(
            id: UUID(), name: "", company: "", mobile: "", phone: "", email: "",
            createdAt: Date()
        )
        try store.add(blankCard)
        XCTAssertTrue(store.search(keyword: "anything").isEmpty)
    }
}
