import XCTest
@testable import camcard_s

/// `CardStore` 标签管理测试（对应 T16 标签筛选）。
final class CardStoreTagsTests: XCTestCase {

    /// 给名片添加标签后可被查找到。
    func testAddTag() throws {
        let store = CardStore()
        let card = try store.add(BusinessCard(name: "陈大卫"))

        try store.addTag("客户", to: card)

        XCTAssertEqual(store.cards.first?.tags, ["客户"])
        XCTAssertEqual(store.cards(withTag: "客户").count, 1)
    }

    /// 空标签或重复标签被忽略。
    func testAddTagIgnoresEmptyAndDuplicate() throws {
        let store = CardStore()
        let card = try store.add(BusinessCard(name: "陈大卫", tags: ["客户"]))

        try store.addTag("   ", to: card)
        try store.addTag("客户", to: card)

        XCTAssertEqual(store.cards.first?.tags, ["客户"])
    }

    /// 从名片移除单个标签。
    func testRemoveTagFromCard() throws {
        let store = CardStore()
        let card = try store.add(BusinessCard(name: "陈大卫", tags: ["客户", "技术"]))

        try store.removeTag("客户", from: card)

        XCTAssertEqual(store.cards.first?.tags, ["技术"])
    }

    /// 全局删除标签：所有名片中的该标签都被移除。
    func testRemoveTagGlobally() throws {
        let store = CardStore()
        try store.add(BusinessCard(name: "A", tags: ["客户", "技术"]))
        try store.add(BusinessCard(name: "B", tags: ["客户"]))

        try store.removeTagGlobally("客户")

        XCTAssertEqual(store.cards(withTag: "客户").count, 0)
        XCTAssertEqual(store.cards[0].tags, ["技术"])
        XCTAssertTrue(store.cards[1].tags.isEmpty)
    }

    /// allTags 去重并排序。
    func testAllTagsUniqueAndSorted() throws {
        let store = CardStore()
        try store.add(BusinessCard(name: "A", tags: ["b", "a"]))
        try store.add(BusinessCard(name: "B", tags: ["a", "c"]))

        XCTAssertEqual(store.allTags, ["a", "b", "c"])
    }

    /// 无标签时 allTags 为空。
    func testAllTagsEmpty() throws {
        let store = CardStore()
        try store.add(BusinessCard(name: "A"))
        XCTAssertTrue(store.allTags.isEmpty)
    }
}