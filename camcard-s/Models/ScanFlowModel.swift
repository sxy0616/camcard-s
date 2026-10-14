import Foundation
import Observation
import UIKit

/// 扫描流程状态机。
///
/// 本阶段（图片获取）只实现前 3 个状态：
/// 1. `idle`       —— 尚未选择图片
/// 2. `imageReady` —— 已拍摄或从相册选择图片，等待用户确认
/// 3. `confirmed`  —— 用户已确认图片，准备进入“名片检测”
///
/// 第 4 个状态（名片已完成识别与保存）属于后续 OCR / 结构化 / 保存阶段，本阶段不实现。
///
/// 状态与 `image` 只能通过下方方法成对变更，外部不可直接改写，避免状态与图片脱节。
@Observable
final class ScanFlowModel {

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

    /// 是否已持有图片。
    var hasImage: Bool { image != nil }

    // MARK: - 事件

    /// 拍摄或选择图片后进入 `imageReady`。
    func setImage(_ image: UIImage) {
        self.image = image
        self.stage = .imageReady
    }

    /// 用户确认当前图片，进入 `confirmed`。无图片时不产生任何状态变化。
    func confirm() {
        guard image != nil else { return }
        stage = .confirmed
    }

    /// 放弃当前图片，回到 `idle`（用于“重新拍摄 / 重新选择 / 取消”）。
    func discardImage() {
        image = nil
        stage = .idle
    }
}
