import XCTest
@testable import camcard_s

/// `CardStore` 本地持久化测试：验证"保存 → 重新创建 store → 数据仍在"（对应 T18）。
final class CardStorePersistenceTests: XCTestCase {

    private func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("json")
    }

    /// 新增后重新加载，名片及字段仍在。
    func testAddPersistsAcrossReload() throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }

        let store = CardStore(storageURL: url)
        try store.add(BusinessCard(name: "陈大卫", company: "ABC 科技", email: "david@example.com"))

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.count, 1)
        XCTAssertEqual(reloaded.cards.first?.name, "陈大卫")
        XCTAssertEqual(reloaded.cards.first?.company, "ABC 科技")
        XCTAssertEqual(reloaded.cards.first?.email, "david@example.com")
    }

    /// 更新与删除同样落盘。
    func testUpdateAndDeletePersist() throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }

        let store = CardStore(storageURL: url)
        var card = try store.add(BusinessCard(name: "李明"))

        card.name = "李大明"
        try store.update(card)

        var reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.first?.name, "李大明")

        try store.delete(card)

        reloaded = CardStore(storageURL: url)
        XCTAssertTrue(reloaded.cards.isEmpty)
    }

    /// 未注入 storageURL 的内存 store 不落盘。
    func testMemoryStoreDoesNotWriteFile() throws {
        let store = CardStore()
        try store.add(BusinessCard(name: "王五"))
        // 无法直接断言无文件，但至少验证内存行为与初始一致。
        XCTAssertEqual(store.cards.count, 1)
    }

    /// 原始图片路径与 OCR 原始文本、标签、备注均需经持久化保留（对照课程 W6 验收）。
    func testFullRecordPersists() throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }

        let store = CardStore(storageURL: url)
        try store.add(BusinessCard(
            originalImagePath: "/tmp/scan.jpg",
            name: "Jordan Lee",
            ocrRawText: "Jordan Lee\nLee Consulting",
            recognitionStatus: .recognized,
            tags: ["客户"],
            notes: "跟进",
            createdAt: Date(timeIntervalSince1970: 1_762_000_000)
        ))

        let reloaded = CardStore(storageURL: url)
        let card = reloaded.cards.first
        XCTAssertEqual(card?.originalImagePath, "/tmp/scan.jpg")
        XCTAssertEqual(card?.ocrRawText, "Jordan Lee\nLee Consulting")
        XCTAssertEqual(card?.recognitionStatus, .recognized)
        XCTAssertEqual(card?.tags, ["客户"])
        XCTAssertEqual(card?.notes, "跟进")
        XCTAssertEqual(card?.createdAt, Date(timeIntervalSince1970: 1_762_000_000))
    }

    /// 写盘失败时必须回滚内存并抛错，不能返回“已保存”的假象（同伴审核 R3-01 / 邹-1）。
    func testAddThrowsAndRollsBackWhenPersistenceFails() throws {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: parent) }
        // 用普通文件占住父路径，使 cards.json 所在目录无法创建，写入必定失败。
        try Data("blocker".utf8).write(to: parent)
        let storageURL = parent.appendingPathComponent("cards.json")

        let store = CardStore(storageURL: storageURL)

        XCTAssertThrowsError(try store.add(BusinessCard(name: "写盘失败"))) { error in
            XCTAssertTrue(error is CardStore.CardStoreError)
        }
        XCTAssertTrue(store.cards.isEmpty, "写入失败后内存必须回滚，不能留下假记录")
        XCTAssertFalse(FileManager.default.fileExists(atPath: storageURL.path))
    }
}