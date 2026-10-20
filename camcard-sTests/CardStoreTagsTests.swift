import XCTest
@testable import camcard_s

/// `CardStore` 标签管理测试（对应 T16 标签筛选）。
final class CardStoreTagsTests: XCTestCase {

    /// 给名片添加标签后可被查找到。
    func testAddTag() {
        let store = CardStore()
        let card = store.add(BusinessCard(name: "陈大卫"))

        store.addTag("客户", to: card)

        XCTAssertEqual(store.cards.first?.tags, ["客户"])
        XCTAssertEqual(store.cards(withTag: "客户").count, 1)
    }

    /// 空标签或重复标签被忽略。
    func testAddTagIgnoresEmptyAndDuplicate() {
        let store = CardStore()
        let card = store.add(BusinessCard(name: "陈大卫", tags: ["客户"]))

        store.addTag("   ", to: card)
        store.addTag("客户", to: card)

        XCTAssertEqual(store.cards.first?.tags, ["客户"])
    }

    /// 从名片移除单个标签。
    func testRemoveTagFromCard() {
        let store = CardStore()
        let card = store.add(BusinessCard(name: "陈大卫", tags: ["客户", "技术"]))

        store.removeTag("客户", from: card)

        XCTAssertEqual(store.cards.first?.tags, ["技术"])
    }

    /// 全局删除标签：所有名片中的该标签都被移除。
    func testRemoveTagGlobally() {
        let store = CardStore()
        store.add(BusinessCard(name: "A", tags: ["客户", "技术"]))
        store.add(BusinessCard(name: "B", tags: ["客户"]))

        store.removeTagGlobally("客户")

        XCTAssertEqual(store.cards(withTag: "客户").count, 0)
        XCTAssertEqual(store.cards[0].tags, ["技术"])
        XCTAssertTrue(store.cards[1].tags.isEmpty)
    }

    /// allTags 去重并排序。
    func testAllTagsUniqueAndSorted() {
        let store = CardStore()
        store.add(BusinessCard(name: "A", tags: ["b", "a"]))
        store.add(BusinessCard(name: "B", tags: ["a", "c"]))

        XCTAssertEqual(store.allTags, ["a", "b", "c"])
    }

    /// 无标签时 allTags 为空。
    func testAllTagsEmpty() {
        let store = CardStore()
        store.add(BusinessCard(name: "A"))
        XCTAssertTrue(store.allTags.isEmpty)
    }
}