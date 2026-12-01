import Foundation
import Observation
import UIKit

/// 扫描流程状态机。
///
/// 完整阶段：
/// 1. `idle`       —— 尚未选择图片
/// 2. `imageReady` —— 已拍摄或从相册选择图片，等待用户确认
/// 3. `confirmed`  —— 用户已确认图片，进入“名片边界检测与校正”
/// 4. 校正完成后持有 `processedImage`，进入 OCR 与人工校正（由路由层控制）
///
/// 状态与 `image` 只能通过下方方法成对变更，外部不可直接改写，避免状态与图片脱节。
@Observable
final class ScanFlowModel {

    /// 非隔离析构，绕开 iOS 26 模拟器上 `swift_task_deinitOnExecutor` 释放已释放内存的运行时缺陷。
    nonisolated deinit {}

    /// 扫描流程阶段。
    enum Stage: Equatable {
        case idle
        case imageReady
        case confirmed
    }

    /// 当前阶段，初始为 `idle`。
    private(set) var stage: Stage = .idle

    /// 当前获取到的名片图片；`idle` 时必为 `nil`。
    private(set) var image: UIImage?

    /// 经边界检测与透视校正后的图片；校正前为 `nil`。
    private(set) var processedImage: UIImage?

    /// 是否已持有图片。
    var hasImage: Bool { image != nil }

    /// 供 OCR 与人工校正使用的图片：优先使用校正图，缺失时回退到原图。
    var imageForRecognition: UIImage? {
        processedImage ?? image
    }

    // MARK: - 事件

    /// 拍摄或选择图片后进入 `imageReady`。
    ///
    /// 进入状态机前先做方向归一化（“方向校正”）：把 EXIF 方向烧制为正立像素，
    /// 保证预览、边界检测叠画、透视校正与 OCR 都基于同一套正立坐标，不会方向错位。
    func setImage(_ image: UIImage) {
        self.image = ImageNormalizer.upright(image)
        self.processedImage = nil
        self.stage = .imageReady
    }

    /// 用户确认当前图片，进入 `confirmed`。无图片时不产生任何状态变化。
    func confirm() {
        guard image != nil else { return }
        stage = .confirmed
    }

    /// 记录透视校正后的图片。校正图缺失时不做变更。
    func setProcessedImage(_ processedImage: UIImage) {
        self.processedImage = processedImage
    }

    /// 放弃当前图片，回到 `idle`（用于“重新拍摄 / 重新选择 / 取消”）。
    func discardImage() {
        image = nil
        processedImage = nil
        stage = .idle
    }
}
