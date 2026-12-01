import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit
import Vision

/// 名片边界：四个角点，采用**归一化坐标，原点在图像左上角、y 向下**。
///
/// 设计约定：
/// - 坐标取值 0…1，与图像尺寸无关，便于在 UI 上做等比叠画与拖拽；
/// - 原点在左上角是 UIKit / CGImage 的惯例，与用户感知一致；
/// - 透视校正时由服务内部一次性转换到 Core Image 的坐标系（原点左下、y 向上）。
struct CardBoundary: Equatable {
    var topLeft: CGPoint
    var topRight: CGPoint
    var bottomLeft: CGPoint
    var bottomRight: CGPoint

    /// 无约束的默认边界：整张图。
    static var fullImage: CardBoundary {
        CardBoundary(
            topLeft: CGPoint(x: 0, y: 0),
            topRight: CGPoint(x: 1, y: 0),
            bottomLeft: CGPoint(x: 0, y: 1),
            bottomRight: CGPoint(x: 1, y: 1)
        )
    }

    /// 四个角点是否都在 [0,1] 范围内（防止拖拽越界导致透视矩阵退化）。
    nonisolated var isUnitNormalized: Bool {
        let corners: [CGPoint] = [topLeft, topRight, bottomLeft, bottomRight]
        for point in corners {
            let withinUnit = point.x.isFinite && point.y.isFinite
                && point.x >= 0 && point.x <= 1
                && point.y >= 0 && point.y <= 1
            if !withinUnit { return false }
        }
        return true
    }
}

/// 名片检测失败原因。
enum CardDetectionError: Error {
    /// 图片无法转换为可处理的位图。
    case invalidImage
    /// Vision 检测本身失败。
    case detectionFailed(underlying: Error)
}

/// 名片边界检测与透视校正服务接口。
///
/// 约定：检测返回 `nil` 表示“未找到清晰边界”（非错误）；校正失败返回 `nil`。
protocol CardDetectionService {
    /// 在图片中找到名片边界；找不到时返回 `nil`。
    func detectBoundary(in image: UIImage) async throws -> CardBoundary?
    /// 依据边界做透视校正与裁剪，得到摆正后的图片；失败返回 `nil`。
    func correctedImage(from image: UIImage, boundary: CardBoundary) -> UIImage?
}

/// 基于 Apple Vision 的端上名片边界检测 + Core Image 透视校正实现。
///
/// 完全离线、图片不出设备。检测使用 `VNDetectRectanglesRequest`（可识别倾斜/透视的名片四边形），
/// 校正使用 `CIPerspectiveCorrection`（四点映射到矩形，含方向归一化）。
final class VisionCardDetectionService: CardDetectionService {

    nonisolated init() {}

    /// 非隔离析构，绕开 iOS 26 模拟器上 `swift_task_deinitOnExecutor` 释放已释放内存的运行时缺陷。
    nonisolated deinit {}

    // MARK: - 检测

    nonisolated func detectBoundary(in image: UIImage) async throws -> CardBoundary? {
        guard let cgImage = image.cgImage else {
            throw CardDetectionError.invalidImage
        }
        return try await Task.detached(priority: .userInitiated) {
            try Self.detect(in: cgImage)
        }.value
    }

    /// 同步执行 Vision 矩形检测（供在后台线程调用）。
    private nonisolated static func detect(in cgImage: CGImage) throws -> CardBoundary? {
        let request = VNDetectRectanglesRequest()
        // 名片宽高比通常在 0.5 ~ 2.0（横版/竖版皆可）；`aspectRatio` 定义为宽/高，
        // 上限需 > 1.0 才能覆盖横版名片（如 90×54mm ≈ 1.64）。
        request.minimumAspectRatio = 0.5
        request.maximumAspectRatio = 2.0
        request.maximumObservations = 1
        request.minimumConfidence = 0.4
        request.quadratureTolerance = 30

        // 检测前先把方向归一化为 up，避免 EXIF 方向影响角点坐标。
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw CardDetectionError.detectionFailed(underlying: error)
        }

        guard let observation = request.results?.first else { return nil }
        return CardBoundary(
            topLeft: Self.topLeftOrigin(observation.topLeft),
            topRight: Self.topLeftOrigin(observation.topRight),
            bottomLeft: Self.topLeftOrigin(observation.bottomLeft),
            bottomRight: Self.topLeftOrigin(observation.bottomRight)
        )
    }

    /// 把 Vision 的归一化角点（原点左下、y 向上）转换为本类型的归一化坐标（原点左上、y 向下）。
    nonisolated static func topLeftOrigin(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: 1 - point.y)
    }

    // MARK: - 透视校正

    nonisolated func correctedImage(from image: UIImage, boundary: CardBoundary) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        guard let corrected = Self.perspectiveCorrectedCGImage(from: cgImage, boundary: boundary) else {
            return nil
        }
        return UIImage(cgImage: corrected)
    }

    /// 使用 `CIPerspectiveCorrection` 做四点透视校正。
    ///
    /// 坐标系：Core Image 原点在左下、y 向上；本类型的 `CardBoundary` 原点在左上、y 向下，
    /// 故此处把归一化 y 翻转为 `1 - y` 后乘上尺寸。
    nonisolated static func perspectiveCorrectedCGImage(
        from cgImage: CGImage,
        boundary: CardBoundary
    ) -> CGImage? {
        let ciImage = CIImage(cgImage: cgImage)
        // 越界或退化边界不做校正，避免产出不可用的图。
        guard boundary.isUnitNormalized else { return nil }
        let size = ciImage.extent.size
        guard size.width > 0, size.height > 0 else { return nil }

        let filter = CIFilter(name: "CIPerspectiveCorrection")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        filter?.setValue(ciPoint(boundary.topLeft, size: size), forKey: "inputTopLeft")
        filter?.setValue(ciPoint(boundary.topRight, size: size), forKey: "inputTopRight")
        filter?.setValue(ciPoint(boundary.bottomLeft, size: size), forKey: "inputBottomLeft")
        filter?.setValue(ciPoint(boundary.bottomRight, size: size), forKey: "inputBottomRight")

        guard let output = filter?.outputImage else { return nil }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        return context.createCGImage(output, from: output.extent)
    }

    /// 归一化角点（原点左上）→ Core Image 坐标（原点左下）。
    nonisolated static func ciPoint(_ point: CGPoint, size: CGSize) -> CIVector {
        CIVector(x: point.x * size.width, y: (1 - point.y) * size.height)
    }
}