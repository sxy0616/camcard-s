import XCTest
import UIKit
@testable import camcard_s

/// `ScanFlowModel` 状态机单元测试。
///
/// 覆盖本阶段要求的前 3 个状态：`idle` → `imageReady` → `confirmed`，
/// 以及非法转换（无图片时确认）、替换图片与重置路径。
final class ScanFlowModelTests: XCTestCase {

    /// 生成一张最小可用图片，仅用于状态机断言，不涉及任何识别。
    private func makeImage(size: CGSize = CGSize(width: 8, height: 8)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    // MARK: - 1. 初始状态

    func testInitialStateIsIdleWithoutImage() {
        let model = ScanFlowModel()
        XCTAssertEqual(model.stage, .idle)
        XCTAssertNil(model.image)
        XCTAssertFalse(model.hasImage)
    }

    // MARK: - 2. 获得图片 → imageReady

    func testSetImageMovesToImageReady() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        XCTAssertEqual(model.stage, .imageReady)
        XCTAssertTrue(model.hasImage)
        XCTAssertNotNil(model.image)
    }

    // MARK: - 3. 无图片确认不产生状态变化

    func testConfirmWithoutImageStaysIdle() {
        let model = ScanFlowModel()
        model.confirm()
        XCTAssertEqual(model.stage, .idle)
        XCTAssertNil(model.image)
    }

    // MARK: - 4. 确认图片 → confirmed

    func testConfirmAfterImageMovesToConfirmed() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.confirm()
        XCTAssertEqual(model.stage, .confirmed)
        XCTAssertTrue(model.hasImage)
    }

    // MARK: - 5. 替换图片回到 imageReady

    func testReplaceImageReturnsToImageReady() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.confirm()
        XCTAssertEqual(model.stage, .confirmed)

        model.setImage(makeImage(size: CGSize(width: 16, height: 16)))
        XCTAssertEqual(model.stage, .imageReady)
    }

    // MARK: - 6. 放弃图片重置为 idle

    func testDiscardImageResetsToIdle() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.confirm()

        model.discardImage()
        XCTAssertEqual(model.stage, .idle)
        XCTAssertNil(model.image)
        XCTAssertFalse(model.hasImage)
    }

    // MARK: - 7. 已 idle 时放弃图片是幂等的

    func testDiscardImageIsIdempotentWhenIdle() {
        let model = ScanFlowModel()
        model.discardImage()
        model.discardImage()
        XCTAssertEqual(model.stage, .idle)
        XCTAssertNil(model.image)
        XCTAssertFalse(model.hasImage)
    }

    // MARK: - 8. 连续确认保持已确认且不丢图片

    func testRepeatedConfirmKeepsConfirmedAndImage() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.confirm()
        model.confirm()
        XCTAssertEqual(model.stage, .confirmed)
        XCTAssertTrue(model.hasImage)
    }

    // MARK: - 9. 获取失败路径（不调用 setImage）不得进入 imageReady

    func testFailureWithoutImageStaysIdle() {
        let model = ScanFlowModel()
        // 模拟“获取失败”：仅做清理，不写入任何图片。
        model.discardImage()
        model.confirm()
        XCTAssertEqual(model.stage, .idle)
        XCTAssertNil(model.image)
    }

    // MARK: - 10. 校正图状态

    /// 设置校正图后，识别用图优先使用校正图。
    func testImageForRecognitionPrefersProcessedImage() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        XCTAssertNil(model.processedImage)
        XCTAssertNotNil(model.imageForRecognition, "校正前应回退到原图")

        let processed = makeImage(size: CGSize(width: 16, height: 16))
        model.setProcessedImage(processed)
        XCTAssertNotNil(model.processedImage)
        XCTAssertEqual(model.imageForRecognition?.size, processed.size, "校正后应优先使用校正图")
    }

    /// 重新设置原图会清空旧校正图，避免沿用上一次的校正结果。
    func testSetImageClearsPreviousProcessedImage() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.setProcessedImage(makeImage(size: CGSize(width: 16, height: 16)))

        model.setImage(makeImage(size: CGSize(width: 32, height: 32)))
        XCTAssertNil(model.processedImage, "换图后必须清空旧校正图")
    }

    /// 放弃图片会同时清空原图与校正图。
    func testDiscardImageClearsProcessedImage() {
        let model = ScanFlowModel()
        model.setImage(makeImage())
        model.setProcessedImage(makeImage(size: CGSize(width: 16, height: 16)))

        model.discardImage()
        XCTAssertNil(model.image)
        XCTAssertNil(model.processedImage)
        XCTAssertNil(model.imageForRecognition)
    }

    // MARK: - 11. 方向校正（EXIF 方向归一化）

    /// 带非 `.up` EXIF 方向的图片进入状态机后应被归一化为正立像素。
    func testSetImageNormalizesEXIFOrientation() {
        let model = ScanFlowModel()
        let cgImage = makeImage(size: CGSize(width: 16, height: 8)).cgImage!
        let rotated = UIImage(cgImage: cgImage, scale: 1, orientation: .right)
        XCTAssertNotEqual(rotated.imageOrientation, .up)

        model.setImage(rotated)
        XCTAssertEqual(model.image?.imageOrientation, .up, "方向校正后应统一为正立像素（.up）")
    }

    /// 已是 `.up` 的图片归一化是幂等的，不改变尺寸。
    func testSetImageKeepsUprightImageSize() {
        let model = ScanFlowModel()
        let image = makeImage(size: CGSize(width: 16, height: 8))
        model.setImage(image)
        XCTAssertEqual(model.image?.imageOrientation, .up)
        XCTAssertEqual(model.image?.size, image.size)
    }
}
