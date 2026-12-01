import Foundation
import ImageIO
import UIKit
import Vision

/// OCR 失败原因。
enum OCRError: Error {
    /// 图片无法转换为可识别的位图。
    case invalidImage
    /// Vision 识别过程本身失败。
    case recognitionFailed(underlying: Error)
}

/// 文字识别服务接口。
///
/// 约定：返回名片图片中的**原始文本**（按阅读顺序拼接，不做字段解析）。
/// 图片中没有可识别文字时返回空字符串，而不是抛错。
protocol OCRService {
    func recognizeText(in image: UIImage) async throws -> String
}

/// 基于 Apple Vision 的端上 OCR 实现。
///
/// 特点：完全离线、无需第三方依赖、图片不出设备。
/// 本阶段直接对整张图识别（名片区域检测与透视校正尚未实现）。
final class VisionOCRService: OCRService {

    nonisolated init() {}

    /// 非隔离析构，绕开 iOS 26 模拟器上 `swift_task_deinitOnExecutor` 释放已释放内存的运行时缺陷。
    nonisolated deinit {}

    nonisolated func recognizeText(in image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw OCRError.invalidImage
        }
        let orientation = Self.cgOrientation(for: image.imageOrientation)

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["zh-Hans", "en-US"]

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw OCRError.recognitionFailed(underlying: error)
        }

        let items = (request.results ?? []).compactMap { observation -> (text: String, boundingBox: CGRect)? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            return (candidate.string, observation.boundingBox)
        }
        return Self.readingOrderText(from: items)
    }

    /// 将带位置的文本片段按阅读顺序（自上而下、同行自左而右）拼接为原始文本。
    ///
    /// Vision 的坐标系原点在左下角，因此 `midY` 越大表示越靠上。
    /// 纯函数，便于单元测试。
    nonisolated static func readingOrderText(from items: [(text: String, boundingBox: CGRect)]) -> String {
        // 同一行的判定阈值（归一化坐标）。
        let lineTolerance: CGFloat = 0.02

        var lines: [[(text: String, boundingBox: CGRect)]] = []
        for item in items.sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
            if let reference = lines.last?.first,
               abs(reference.boundingBox.midY - item.boundingBox.midY) <= lineTolerance {
                lines[lines.count - 1].append(item)
            } else {
                lines.append([item])
            }
        }

        return lines
            .map { line in
                line.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                    .map(\.text)
                    .joined(separator: " ")
            }
            .joined(separator: "\n")
    }

    /// 由 UIKit 图片方向映射为 Vision 需要的 Core Graphics 方向。
    nonisolated static func cgOrientation(for uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
