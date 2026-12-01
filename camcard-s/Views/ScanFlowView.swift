import SwiftUI
import UIKit

/// 扫描流程的路由节点。
private enum ScanRoute: Hashable {
    /// 图片预览 / 确认。
    case preview
    /// 名片边界检测与透视校正。
    case detection
    /// OCR 识别结果。
    case ocr
    /// 人工校正。
    case correction
}

/// “重新获取图片”的来源。
enum ScanSource: Hashable {
    case camera
    case library
}

/// 进入扫描流程时直接打开的图片来源。
enum ScanInitialSource: Hashable {
    case camera
    case library
}

/// 一次图片获取失败的上下文：记录来源，用于生成提示并支持重试。
private struct AcquisitionFailure {
    let source: ScanSource
    let error: ImageAcquisitionError
}

/// 待执行动作：把“关闭模态 / 返回入口”与“进入预览 / 打开模态”拆分到不同的渲染周期，
/// 避免 SwiftUI 在页面转场尚未完成时再次 push 或呈现模态，导致丢页、闪空态或转场竞争。
private enum PendingAction {
    /// 已成功获得图片，待进入预览。
    case presentPreview(UIImage)
    /// 待打开相机（重新拍摄）。
    case openCamera
    /// 待打开照片选择器（重新选择）。
    case openPhotoPicker
    /// 图片获取失败，待提示用户。
    case showFailure(AcquisitionFailure)
}

/// 扫描流程容器：串联“拍摄/导入 → 预览 → 校正 → OCR → 人工校正 → 保存”。
///
/// 状态由 `ScanFlowModel` 统一持有；本视图只负责导航栈与弹层调度，不做任何识别或保存。
/// 由首页以全屏方式呈现，可指定 `startWith` 直接进入相机或相册（对应原版底部相机快捷入口与“+”菜单）。
struct ScanFlowView: View {
    /// 进入后直接打开的图片来源；`nil` 时展示入口选择页。
    let startWith: ScanInitialSource?
    /// 当前名片夹中的名片数量，用于取景页右下角的张数提示。
    let cardCount: Int
    /// OCR 服务，默认使用端上 Vision；可注入以便预览/测试。
    let ocrService: OCRService
    /// 名片边界检测与校正服务，默认使用端上 Vision；可注入以便预览/测试。
    let detectionService: CardDetectionService

    /// 保存图片、OCR 原始文本与校正后的字段；返回已持久化的名片。
    /// 抛出错误时校正页会提示失败并停留，避免“保存成功”的假象。
    var onSave: (UIImage, UIImage?, String, ContactFields) throws -> BusinessCard
    /// 保存成功回调，由上层关闭全屏并进入详情页。
    var onSaved: (BusinessCard) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var model = ScanFlowModel()
    @State private var path: [ScanRoute] = []
    @State private var isCameraPresented = false
    @State private var isPhotoPickerPresented = false

    /// OCR 原始文本，跨 OCR 页与校正页传递。
    @State private var ocrRawText: String = ""

    /// 跨渲染周期待执行的动作，见 `PendingAction`。
    @State private var pendingAction: PendingAction?
    /// 最近一次图片获取失败。
    @State private var failure: AcquisitionFailure?
    /// 是否已经消费了“直接进入相机/相册”的初始动作。
    @State private var didStartInitialSource = false
    /// 是否已经成功拿到过图片（用于区分“首次取消”和“流程中取消”）。
    @State private var hasEnteredFlow = false

    init(
        startWith: ScanInitialSource? = nil,
        cardCount: Int = 0,
        ocrService: OCRService = VisionOCRService(),
        detectionService: CardDetectionService = VisionCardDetectionService(),
        onSave: @escaping (UIImage, UIImage?, String, ContactFields) throws -> BusinessCard,
        onSaved: @escaping (BusinessCard) -> Void = { _ in }
    ) {
        self.startWith = startWith
        self.cardCount = cardCount
        self.ocrService = ocrService
        self.detectionService = detectionService
        self.onSave = onSave
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScanEntryView(
                cardCount: cardCount,
                onCapture: { isCameraPresented = true },
                onImport: { isPhotoPickerPresented = true },
                onCancel: { dismiss() }
            )
            .navigationDestination(for: ScanRoute.self) { route in
                destination(for: route)
            }
        }
        .tint(BrandTheme.blue)
        .task {
            guard !didStartInitialSource else { return }
            didStartInitialSource = true
            guard let startWith else { return }
            await Task.yield()
            switch startWith {
            case .camera:
                // 无相机环境（模拟器）停留在取景页，由快门降级为相册导入。
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    isCameraPresented = true
                }
            case .library: isPhotoPickerPresented = true
            }
        }
        .onChange(of: path) { _, newValue in
            // 返回入口是一次导航转场：推迟一帧再打开相机/相册，
            // 避免“转场尚未完成即呈现模态”的竞争。
            guard newValue.isEmpty else { return }
            Task { @MainActor in
                await Task.yield()
                openPendingModal()
            }
        }
        .fullScreenCover(isPresented: $isCameraPresented, onDismiss: handleModalDismissed) {
            cameraView
        }
        .sheet(isPresented: $isPhotoPickerPresented, onDismiss: handleModalDismissed) {
            photoPickerView
        }
        .alert("无法读取图片", isPresented: failureAlertBinding) {
            Button(retryButtonTitle) { retryAfterFailure() }
            Button("取消", role: .cancel) { failure = nil }
        } message: {
            Text(failureMessage)
        }
    }

    // MARK: - 弹层

    private var cameraView: some View {
        CameraCaptureView(
            onCaptured: { image in
                // 先保留图片，再关闭相机；预览在 onDismiss 之后才进入。
                pendingAction = .presentPreview(image)
                isCameraPresented = false
            },
            onFailure: { error in
                pendingAction = .showFailure(AcquisitionFailure(source: .camera, error: error))
                isCameraPresented = false
            },
            onCancel: { isCameraPresented = false }
        )
    }

    private var photoPickerView: some View {
        PhotoPickerView(
            onPicked: { image in
                pendingAction = .presentPreview(image)
                isPhotoPickerPresented = false
            },
            onFailure: { error in
                pendingAction = .showFailure(AcquisitionFailure(source: .library, error: error))
                isPhotoPickerPresented = false
            },
            onCancel: { isPhotoPickerPresented = false }
        )
    }

    // MARK: - 路由

    @ViewBuilder
    private func destination(for route: ScanRoute) -> some View {
        switch route {
        case .preview:
            CardImagePreviewView(
                model: model,
                onConfirm: {
                    model.confirm()
                    path.append(.detection)
                },
                onRetake: { restart(from: .camera) },
                onReselect: { restart(from: .library) },
                onCancel: { dismiss() }
            )
        case .detection:
            CardDetectionView(
                model: model,
                detectionService: detectionService,
                onConfirm: { correctedImage in
                    model.setProcessedImage(correctedImage)
                    path.append(.ocr)
                },
                onRetake: { restart(from: .camera) },
                onReselect: { restart(from: .library) }
            )
        case .ocr:
            OCRRecognizeView(
                model: model,
                ocrService: ocrService,
                onContinue: { rawText in
                    ocrRawText = rawText
                    path.append(.correction)
                }
            )
        case .correction:
            CardCorrectionView(
                image: model.imageForRecognition,
                rawText: ocrRawText,
                onSave: { fields in
                    guard let image = model.image else { return }
                    let card = try onSave(image, model.processedImage, ocrRawText, fields)
                    onSaved(card)
                }
            )
        }
    }

    // MARK: - 状态流转

    /// 进入预览页。由模态 `onDismiss` 触发，确保此时模态已完全关闭。
    private func showPreview(for image: UIImage) {
        model.setImage(image)
        hasEnteredFlow = true
        path = [.preview]
    }

    /// 重新拍摄 / 重新选择：先安全返回入口，待转场结束后再打开对应来源。
    /// 注意：此处**不**清空当前图片，避免预览页在转场动画中闪出空态；
    /// 旧图片会在新图片获取成功时被替换，或在取消/失败时被清理。
    private func restart(from source: ScanSource) {
        pendingAction = source == .camera ? .openCamera : .openPhotoPicker
        path = []
    }

    /// 模态关闭后的统一处理：区分“成功获得图片 / 获取失败 / 用户取消”，
    /// 三种情况都不会残留旧图片或错误状态，也不会把无效图片写入 `ScanFlowModel`。
    private func handleModalDismissed() {
        guard let action = pendingAction else {
            // 用户主动取消：清理可能存在的旧图片。
            model.discardImage()
            // 若是由首页“拍照/相册”直接进入、且尚未产生任何结果，取消就退出整个流程。
            if startWith != nil, !hasEnteredFlow {
                dismiss()
            }
            return
        }
        pendingAction = nil
        switch action {
        case .presentPreview(let image):
            showPreview(for: image)
        case .showFailure(let failed):
            // 失败不写入模型；清掉旧图片后再提示。
            model.discardImage()
            failure = failed
        case .openCamera, .openPhotoPicker:
            // 不应在模态关闭时消费，交由返回入口后的处理。
            break
        }
    }

    /// 返回入口后，按需打开待执行的模态。
    private func openPendingModal() {
        guard let action = pendingAction else { return }
        switch action {
        case .openCamera:
            pendingAction = nil
            isCameraPresented = true
        case .openPhotoPicker:
            pendingAction = nil
            isPhotoPickerPresented = true
        case .presentPreview, .showFailure:
            break
        }
    }

    // MARK: - 失败提示

    private var failureAlertBinding: Binding<Bool> {
        Binding(
            get: { failure != nil },
            set: { isPresented in
                if !isPresented { failure = nil }
            }
        )
    }

    private var retryButtonTitle: String {
        guard let failure else { return "重试" }
        switch failure.source {
        case .camera: return "重试拍摄"
        case .library: return "重新选择"
        }
    }

    private var failureMessage: String {
        guard let failure else { return "" }
        switch failure.source {
        case .camera:
            return "相机未能返回有效图片，请重试。"
        case .library:
            switch failure.error {
            case .unreadableImage:
                return "无法读取所选图片，请重新选择。"
            case .loadFailed:
                return "图片读取失败，请重新选择。"
            }
        }
    }

    /// 失败后重试：按来源重新打开对应模态。alert 正在关闭，
    /// 推迟一帧再呈现，避免与 alert 退场竞争。
    private func retryAfterFailure() {
        guard let failed = failure else { return }
        failure = nil
        let source = failed.source
        Task { @MainActor in
            await Task.yield()
            switch source {
            case .camera: isCameraPresented = true
            case .library: isPhotoPickerPresented = true
            }
        }
    }
}

#Preview {
    ScanFlowView { _, _, _, _ in
        BusinessCard(name: "预览")
    }
}
