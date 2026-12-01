import XCTest
import UIKit
@testable import camcard_s

/// CardImageStore 文件 I/O 单元测试。
final class CardImageStoreTests: XCTestCase {

    /// 生成一张纯色小图，避免依赖外部素材。
    private func makeImage() -> UIImage {
        let size = CGSize(width: 12, height: 12)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// 保存应写入真实文件并返回可用路径。
    func testSaveWritesFileAndReturnsReadablePath() throws {
        let image = makeImage()
        let path = CardImageStore.save(image)

        let unwrappedPath = try XCTUnwrap(path, "保存图片应返回路径")
        XCTAssertTrue(FileManager.default.fileExists(atPath: unwrappedPath), "返回的路径应存在对应文件")

        let data = try Data(contentsOf: URL(fileURLWithPath: unwrappedPath))
        XCTAssertFalse(data.isEmpty, "写入的图片文件应非空")

        // 清理测试产物。
        try? FileManager.default.removeItem(atPath: unwrappedPath)
    }

    /// 多张图片应保存为不同文件，互不覆盖。
    func testMultipleSavesProduceDistinctFiles() throws {
        let first = try XCTUnwrap(CardImageStore.save(makeImage()))
        let second = try XCTUnwrap(CardImageStore.save(makeImage()))

        XCTAssertNotEqual(first, second, "不同名片图片应写入不同文件")
        XCTAssertTrue(FileManager.default.fileExists(atPath: first))
        XCTAssertTrue(FileManager.default.fileExists(atPath: second))

        try? FileManager.default.removeItem(atPath: first)
        try? FileManager.default.removeItem(atPath: second)
    }

    /// 保存后的卡片应能被数据层记录并出现在列表中。
    func testSavedCardAppearsInStore() throws {
        let store = CardStore()
        let path = try XCTUnwrap(CardImageStore.save(makeImage()))
        let card = try store.add(BusinessCard(originalImagePath: path))

        XCTAssertEqual(store.cards.count, 1)
        XCTAssertEqual(store.cards.first?.originalImagePath, path)
        XCTAssertEqual(store.cards.first?.id, card.id)

        try? FileManager.default.removeItem(atPath: path)
    }
}
