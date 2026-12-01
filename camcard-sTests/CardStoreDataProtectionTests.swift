import XCTest
@testable import camcard_s

/// `CardStore` 数据读取失败保护与恢复测试。
///
/// 覆盖：解码失败写保护、备份成功/失败、开始新库授权、无效删除不触发写入、
/// 以及正常读写不回归。全部使用独立临时目录；备份失败通过注入 `backupHandler` 模拟。
final class CardStoreDataProtectionTests: XCTestCase {

    // MARK: - 辅助

    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func cardsFileURL(in directory: URL) -> URL {
        directory.appendingPathComponent("cards.json")
    }

    private func readText(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    /// 按文件名约定查找读取失败后产生的备份文件。
    private func backupFiles(in directory: URL) throws -> [URL] {
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        return names
            .filter { $0.hasPrefix("cards.corrupted-") && $0.hasSuffix(".json") }
            .sorted()
            .map { directory.appendingPathComponent($0) }
    }

    // MARK: - 首次启动

    func testMissingFileInitializesEmptyListWithoutError() throws {
        let directory = try makeTempDirectory()

        let store = CardStore(storageURL: cardsFileURL(in: directory))

        XCTAssertTrue(store.cards.isEmpty)
        XCTAssertEqual(store.dataFileStatus, .ready)
        XCTAssertFalse(store.dataFileStatus.isWriteProtected)
    }

    // MARK: - 解码失败：写保护 + 备份

    /// 1. 文件解码失败后，原始文件内容保持不变。
    func testUnreadableFileKeepsOriginalAndEntersWriteProtection() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "这不是 JSON{{{"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)

        XCTAssertTrue(store.dataFileStatus.isWriteProtected)
        XCTAssertTrue(store.cards.isEmpty, "失败时不得把数据当作空名片夹继续使用")
        XCTAssertEqual(try readText(url), corrupt, "原始文件内容必须保持不变")
    }

    /// 2. 备份成功后，备份文件与原文件内容相同。
    func testBackupSucceedsAndMatchesOriginal() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "[{\"broken\": true"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        _ = CardStore(storageURL: url)

        let backups = try backupFiles(in: directory)
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try readText(backups[0]), corrupt)
        XCTAssertEqual(try readText(url), corrupt)
    }

    /// 3. 备份失败后，仍然保持写保护。
    func testBackupFailureKeepsWriteProtection() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "corrupt"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url, backupHandler: { _ in false })

        XCTAssertEqual(store.dataFileStatus, .backupFailed)
        XCTAssertTrue(store.dataFileStatus.isWriteProtected)

        XCTAssertThrowsError(try store.add(BusinessCard(name: "新增"))) { error in
            XCTAssertTrue(error is CardStore.CardStoreError)
        }
        XCTAssertEqual(try readText(url), corrupt, "备份失败时写操作也不得触碰原文件")
        XCTAssertTrue(store.cards.isEmpty, "写保护状态下写入必须失败并回滚内存，不能假成功")
    }

    /// 4. 备份失败后，不允许开始新名片库。
    func testBackupFailureBlocksStartingFreshLibrary() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "corrupt"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url, backupHandler: { _ in false })
        store.startFreshLibraryAfterBackup()

        XCTAssertEqual(store.dataFileStatus, .backupFailed, "备份失败时不得开始新库")
        XCTAssertTrue(store.dataFileStatus.isWriteProtected)
        XCTAssertEqual(try readText(url), corrupt)
    }

    /// 5. 点击“暂不处理”后，仍保持写保护。
    func testDismissWarningKeepsWriteProtection() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "corrupt"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)
        XCTAssertEqual(store.dataFileStatus, .backupSucceeded)

        store.dismissDataReadWarning()

        XCTAssertTrue(store.dataWarningDismissed)
        XCTAssertTrue(store.dataFileStatus.isWriteProtected, "关闭告警不等于解除写保护")
    }

    /// 6. 备份成功并明确开始新名片库后，允许新增数据。
    func testStartFreshLibraryAfterBackupAllowsAdding() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        try "corrupt".write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)
        XCTAssertEqual(store.dataFileStatus, .backupSucceeded)

        store.startFreshLibraryAfterBackup()
        XCTAssertEqual(store.dataFileStatus, .freshLibrary)
        XCTAssertTrue(store.cards.isEmpty)

        try store.add(BusinessCard(name: "新名片"))

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.count, 1)
        XCTAssertEqual(reloaded.cards.first?.name, "新名片")
        XCTAssertEqual(reloaded.dataFileStatus, .ready)
    }

    /// 7. 开始新名片库后，无有效数据变化时，删除不存在的名片不得覆盖原文件。
    func testStartFreshLibraryDoesNotOverwriteOriginalOnNoopDelete() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let corrupt = "corrupt-of-old-library"
        try corrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)
        store.startFreshLibraryAfterBackup()
        XCTAssertEqual(store.dataFileStatus, .freshLibrary)

        try store.delete(BusinessCard(name: "不存在的名片"))
        XCTAssertEqual(try readText(url), corrupt, "开始新库后若无有效变化，不得覆盖原文件")
    }

    /// 8. 新增新名片后，可以正常写入新数据集。
    func testAddingAfterFreshLibraryPersistsNewDataSet() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        try "corrupt-old".write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)
        store.startFreshLibraryAfterBackup()
        try store.add(BusinessCard(name: "新名片A", company: "公司A"))

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.count, 1)
        XCTAssertEqual(reloaded.cards.first?.name, "新名片A")
        XCTAssertEqual(reloaded.cards.first?.company, "公司A")
        XCTAssertEqual(reloaded.dataFileStatus, .ready)
    }

    // MARK: - 无效持久化操作

    /// 9. 删除不存在的名片不触发写入。
    func testDeletingNonexistentCardSkipsPersist() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)

        let store = CardStore(storageURL: url)
        let a = try store.add(BusinessCard(name: "A"))
        let before = try readText(url)

        try store.delete(BusinessCard(name: "不存在的名片"))
        XCTAssertEqual(try readText(url), before, "无实际删除不得触发写入")

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.map(\.id), [a.id])
    }

    /// 10. 删除不存在的全局标签不触发写入。
    func testRemovingNonexistentTagSkipsPersist() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)

        let store = CardStore(storageURL: url)
        try store.add(BusinessCard(name: "A", tags: ["客户"]))
        let before = try readText(url)

        try store.removeTagGlobally("不存在的标签")
        XCTAssertEqual(try readText(url), before, "无实际标签变化不得触发写入")

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.first?.tags, ["客户"])
    }

    /// 11. 正常删除最后一张已有名片，仍然能够保存空数组。
    func testDeletingLastCardSavesEmptyArray() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)

        let store = CardStore(storageURL: url)
        let a = try store.add(BusinessCard(name: "唯一名片"))
        try store.delete(a)

        let reloaded = CardStore(storageURL: url)
        XCTAssertTrue(reloaded.cards.isEmpty, "删除最后一张名片应保存空数组")
        XCTAssertEqual(reloaded.dataFileStatus, .ready)
    }

    /// 12. 旧备份在新数据写入后仍然完整存在。
    func testBackupSurvivesAfterNewDataWritten() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)
        let oldCorrupt = "old-unreadable-content"
        try oldCorrupt.write(to: url, atomically: true, encoding: .utf8)

        let store = CardStore(storageURL: url)
        XCTAssertEqual(try backupFiles(in: directory).count, 1)

        store.startFreshLibraryAfterBackup()
        try store.add(BusinessCard(name: "新名片"))

        let surviving = try backupFiles(in: directory)
        XCTAssertEqual(surviving.count, 1, "新数据写入后旧备份仍应保留")
        XCTAssertEqual(try readText(surviving[0]), oldCorrupt)
    }

    // MARK: - 正常读写不回归

    /// 文件存在且可解码时，新增/更新/删除与重启恢复完全正常。
    func testNormalReadWriteCycleStillWorks() throws {
        let directory = try makeTempDirectory()
        let url = cardsFileURL(in: directory)

        let store = CardStore(storageURL: url)
        var card = try store.add(BusinessCard(name: "A", tags: ["客户"]))
        card.name = "B"
        try store.update(card)

        let reloaded = CardStore(storageURL: url)
        XCTAssertEqual(reloaded.cards.count, 1)
        XCTAssertEqual(reloaded.cards.first?.name, "B")
        XCTAssertEqual(reloaded.cards.first?.tags, ["客户"])
        XCTAssertEqual(reloaded.dataFileStatus, .ready)

        try reloaded.delete(card)
        let afterDelete = CardStore(storageURL: url)
        XCTAssertTrue(afterDelete.cards.isEmpty)
        XCTAssertEqual(afterDelete.dataFileStatus, .ready)
    }
}