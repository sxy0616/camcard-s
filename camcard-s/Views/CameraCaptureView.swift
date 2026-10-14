import SwiftUI
import AVFoundation
import UIKit

/// 相机拍摄页。
///
/// 职责：
/// - 判断相机是否可用（模拟器或无相机设备时给出明确提示，不假装能拍）；
/// - 按授权状态分别处理：未决定时请求、被拒绝时提供“前往设置”、受限时给出不可自行授权的说明；
/// - 拍摄成功后通过 `onCaptured` 交回图片，缺少有效原图时通过 `onFailure` 上报失败，取消时调用 `onCancel`；
/// - 前往系统设置后不关闭本页，并在返回前台时重新检查授权，授权通过则自动恢复拍摄。
///
/// 依赖 UIKit / AVFoundation，仅适用于 iOS。**需要回到 Mac 验证**：真机拍摄、
/// 权限弹窗与拒绝/受限分支，以及从设置返回后的授权恢复；模拟器只能验证“不支持相机”分支。
struct CameraCaptureView: View {
    /// 拍摄成功回调，携带原始图片。
    var onCaptured: (UIImage) -> Void
    /// 拍摄失败回调（例如回调中没有有效原图）。
    var onFailure: (ImageAcquisitionError) -> Void
    /// 取消/关闭回调（含用户取消拍摄、权限受限或拒绝后放弃）。
    var onCancel: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    @State private var status: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    /// 是否刚从“系统设置”返回，用于回到前台时刷新授权状态。
    @State private var isAwaitingSettingsReturn = false

    /// 当前环境是否具备可用相机（模拟器返回 false）。
    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            content
        }
        .task { await requestCameraAccessIfNeeded() }
        .onChange(of: scenePhase) { _, newPhase in
            // 从系统设置返回前台时，重新检查授权状态。
            guard newPhase == .active, isAwaitingSettingsReturn else { return }
            isAwaitingSettingsReturn = false
            refreshAuthorizationStatus()
        }
    }

    @ViewBuilder
    private var content: some View {
        if !isCameraAvailable {
            notice(
                icon: "camera.badge.ellipsis",
                title: "当前环境不支持相机",
                detail: "模拟器或该设备没有可用相机，请在真机上拍摄名片。",
                showsSettingsButton: false
            )
        } else {
            switch status {
            case .authorized:
                CameraPicker(onCaptured: onCaptured, onFailure: onFailure, onCancel: onCancel)
                    .ignoresSafeArea()
            case .notDetermined:
                notice(
                    icon: "camera.fill",
                    title: "正在请求相机权限…",
                    detail: "请在弹出的系统提示中允许访问相机。",
                    showsSettingsButton: false
                )
            case .denied:
                notice(
                    icon: "camera.fill",
                    title: "未获得相机权限",
                    detail: "请在系统设置中允许本应用访问相机后重试。",
                    showsSettingsButton: true
                )
            case .restricted:
                notice(
                    icon: "lock.fill",
                    title: "相机访问受限",
                    detail: "此设备限制了相机访问，例如家长控制或设备管理策略，无法在此处自行开启。",
                    showsSettingsButton: false
                )
            @unknown default:
                notice(
                    icon: "camera.fill",
                    title: "相机不可用",
                    detail: "暂时无法确定相机权限状态，请稍后重试。",
                    showsSettingsButton: true
                )
            }
        }
    }

    /// 统一的提示页：仅在确有必要时提供“前往设置”入口（如 `.denied`）。
    private func notice(icon: String, title: String, detail: String, showsSettingsButton: Bool) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.white.opacity(0.8))

            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                if showsSettingsButton {
                    Button("前往设置") { openAppSettings() }
                        .buttonStyle(.borderedProminent)
                }
                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
                    .tint(.white)
            }
        }
        .foregroundStyle(.white)
        .padding()
    }

    /// 首次进入时请求相机权限；已有结果则直接沿用系统状态，不重复弹窗。
    private func requestCameraAccessIfNeeded() async {
        guard isCameraAvailable, status == .notDetermined else { return }
        let granted = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
        status = granted ? .authorized : .denied
    }

    /// 打开本应用的系统设置页，但**不**关闭相机页；等待返回前台后再刷新授权。
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        isAwaitingSettingsReturn = true
        UIApplication.shared.open(url)
    }

    /// 重新读取授权状态。若已授权，`content` 会自动切换到拍摄界面。
    private func refreshAuthorizationStatus() {
        status = AVCaptureDevice.authorizationStatus(for: .video)
    }
}

/// `UIImagePickerController` 的 SwiftUI 封装，仅暴露相机拍摄能力。
///
/// 采用系统相机界面而非自建 AVFoundation 预览：本阶段只要求“获得图片”，
/// 自建相机 UI 与名片取景框属于后续阶段。采集会话的启停由 UIKit 在呈现/销毁时自行管理。
private struct CameraPicker: UIViewControllerRepresentable {
    var onCaptured: (UIImage) -> Void
    var onFailure: (ImageAcquisitionError) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCaptured: onCaptured, onFailure: onFailure, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.modalPresentationStyle = .fullScreen
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCaptured: (UIImage) -> Void
        private let onFailure: (ImageAcquisitionError) -> Void
        private let onCancel: () -> Void

        init(
            onCaptured: @escaping (UIImage) -> Void,
            onFailure: @escaping (ImageAcquisitionError) -> Void,
            onCancel: @escaping () -> Void
        ) {
            self.onCaptured = onCaptured
            self.onFailure = onFailure
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            // 有原图即成功；缺少有效原图属于真实失败，而非用户取消。
            if let image = info[.originalImage] as? UIImage {
                onCaptured(image)
            } else {
                onFailure(.unreadableImage)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}
