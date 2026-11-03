import XCTest
import UIKit
@testable import camcard_s

/// 名片边界检测与透视校正服务单元测试（对应 Reference Test Suite T06）。
///
/// 覆盖可在单机上确定性验证的部分：
/// - 归一化边界结构与 [0,1] 范围校验；
/// - Vision 角点（左下原点）→ 本类型角点（左上原点）的坐标翻转；
/// - 归一化坐标 → Core Image 坐标（左下原点）的换算；
/// - 等比缩放（aspect-fit）布局矩形；
/// - 无效图片检测抛错、越界边界拒绝校正。
///
/// 说明：真实倾斜名片的 Vision 检测结果依赖真实图片，属于设备/数据相关验证，
/// 不在此单元测试中断言具体角点值。
final class CardDetectionServiceTests: XCTestCase {

    private func makeCGImage(size: CGSize = CGSize(width: 40, height: 24)) -> CGImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        return image.cgImage!
    }

    // MARK: - 1. 默认整图边界

    func testFullImageBoundaryCoversWholeImage() {
        let boundary = CardBoundary.fullImage
        XCTAssertEqual(boundary.topLeft, CGPoint(x: 0, y: 0))
        XCTAssertEqual(boundary.topRight, CGPoint(x: 1, y: 0))
        XCTAssertEqual(boundary.bottomLeft, CGPoint(x: 0, y: 1))
        XCTAssertEqual(boundary.bottomRight, CGPoint(x: 1, y: 1))
        XCTAssertTrue(boundary.isUnitNormalized)
    }

    // MARK: - 2. [0,1] 范围校验

    func testBoundaryWithinUnitSquareIsValid() {
        let boundary = CardBoundary(
            topLeft: CGPoint(x: 0.1, y: 0.1),
            topRight: CGPoint(x: 0.9, y: 0.1),
            bottomLeft: CGPoint(x: 0.1, y: 0.9),
            bottomRight: CGPoint(x: 0.9, y: 0.9)
        )
        XCTAssertTrue(boundary.isUnitNormalized)
    }

    func testBoundaryOutsideUnitSquareIsInvalid() {
        var boundary = CardBoundary.fullImage
        boundary.bottomRight = CGPoint(x: 1.2, y: 0.9)
        XCTAssertFalse(boundary.isUnitNormalized, "越界角点应被判定为无效，避免透视矩阵退化")
    }

    func testBoundaryWithNaNIsInvalid() {
        var boundary = CardBoundary.fullImage
        boundary.topLeft = CGPoint(x: .nan, y: 0.5)
        XCTAssertFalse(boundary.isUnitNormalized)
    }

    // MARK: - 3. Vision 坐标（左下原点）→ 左上原点

    func testTopLeftOriginFlipsYAxis() {
        let converted = VisionCardDetectionService.topLeftOrigin(CGPoint(x: 0.25, y: 0.4))
        XCTAssertEqual(converted.x, 0.25, accuracy: 1e-9)
        XCTAssertEqual(converted.y, 0.6, accuracy: 1e-9, "Vision 原点左下，转换后应翻转 y")
    }

    func testTopLeftOriginMapsBottomToTop() {
        // Vision 底部（y=0）转换为左上原点的底部（y=1）。
        XCTAssertEqual(VisionCardDetectionService.topLeftOrigin(CGPoint(x: 0.5, y: 0)).y, 1, accuracy: 1e-9)
        // Vision 顶部（y=1）转换为左上原点的顶部（y=0）。
        XCTAssertEqual(VisionCardDetectionService.topLeftOrigin(CGPoint(x: 0.5, y: 1)).y, 0, accuracy: 1e-9)
    }

    // MARK: - 4. 归一化坐标 → Core Image 坐标（左下原点）

    func testCIPointConvertsToPixelCoordinates() {
        let point = VisionCardDetectionService.ciPoint(
            CGPoint(x: 0.5, y: 0.5),
            size: CGSize(width: 100, height: 200)
        )
        XCTAssertEqual(point.x, 50, accuracy: 1e-9)
        XCTAssertEqual(point.y, 100, accuracy: 1e-9)
    }

    func testCIPointFlipsYForBottomLeftOrigin() {
        // 左上原点 (0,0) → Core Image 左下原点的左上角 (0, height)。
        let topLeft = VisionCardDetectionService.ciPoint(
            CGPoint(x: 0, y: 0),
            size: CGSize(width: 100, height: 200)
        )
        XCTAssertEqual(topLeft.x, 0, accuracy: 1e-9)
        XCTAssertEqual(topLeft.y, 200, accuracy: 1e-9)
    }

    // MARK: - 5. 等比缩放布局矩形

    func testAspectFitRectCentersWideImage() {
        // 图片 200x100 放入 400x400 容器：按宽度缩放为 400x200，居中。
        let rect = CardDetectionView.aspectFitRect(
            imageSize: CGSize(width: 200, height: 100),
            in: CGSize(width: 400, height: 400)
        )
        XCTAssertEqual(rect.width, 400, accuracy: 1e-6)
        XCTAssertEqual(rect.height, 200, accuracy: 1e-6)
        XCTAssertEqual(rect.minX, 0, accuracy: 1e-6)
        XCTAssertEqual(rect.midY, 200, accuracy: 1e-6)
    }

    func testAspectFitRectFillsTallImage() {
        // 图片 100x200 放入 400x400 容器：按高度缩放为 200x400，水平居中。
        let rect = CardDetectionView.aspectFitRect(
            imageSize: CGSize(width: 100, height: 200),
            in: CGSize(width: 400, height: 400)
        )
        XCTAssertEqual(rect.width, 200, accuracy: 1e-6)
        XCTAssertEqual(rect.height, 400, accuracy: 1e-6)
        XCTAssertEqual(rect.midX, 200, accuracy: 1e-6)
        XCTAssertEqual(rect.minY, 0, accuracy: 1e-6)
    }

    func testAspectFitRectHandlesZeroSize() {
        let rect = CardDetectionView.aspectFitRect(
            imageSize: .zero,
            in: CGSize(width: 100, height: 100)
        )
        XCTAssertEqual(rect, CGRect(origin: .zero, size: CGSize(width: 100, height: 100)))
    }

    // MARK: - 6. 无效图片检测抛错

    func testDetectBoundaryThrowsOnImageWithoutCGImage() async {
        let service = VisionCardDetectionService()
        do {
            _ = try await service.detectBoundary(in: UIImage())
            XCTFail("无 CGImage 的图片应抛出 invalidImage")
        } catch let error as CardDetectionError {
            guard case .invalidImage = error else {
                return XCTFail("期望 invalidImage，实际为 \(error)")
            }
        } catch {
            XCTFail("期望 CardDetectionError，实际为 \(error)")
        }
    }

    // MARK: - 7. 越界边界拒绝校正

    func testCorrectedImageReturnsNilForOutOfRangeBoundary() {
        let service = VisionCardDetectionService()
        var boundary = CardBoundary.fullImage
        boundary.topLeft = CGPoint(x: -0.1, y: 0.2)
        let result = service.correctedImage(from: UIImage(cgImage: makeCGImage()), boundary: boundary)
        XCTAssertNil(result, "越界边界不应产出校正图")
    }

    // MARK: - 8. 合法边界可产出校正图

    func testCorrectedImageSucceedsForValidBoundary() {
        let service = VisionCardDetectionService()
        let boundary = CardBoundary(
            topLeft: CGPoint(x: 0.1, y: 0.1),
            topRight: CGPoint(x: 0.9, y: 0.1),
            bottomLeft: CGPoint(x: 0.1, y: 0.9),
            bottomRight: CGPoint(x: 0.9, y: 0.9)
        )
        let result = service.correctedImage(from: UIImage(cgImage: makeCGImage()), boundary: boundary)
        XCTAssertNotNil(result, "合法四点边界应可完成透视校正")
        XCTAssertEqual(result?.imageOrientation, .up)
    }
}
