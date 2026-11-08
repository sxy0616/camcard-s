import PhotosUI
import Photos
import SwiftUI
import UIKit

/// 照片选择页：带相册权限流程的照片导入。
///
/// 与相机页对称，按 `PHAuthorizationStatus` 分别处理：
/// - 未决定：先请求相册权限；
/// - 已授权/受限可读：呈现系统照片选择器；
/// - 被拒绝：显示“前往设置”提示，不打开选择器（用于覆盖课程“相册权限拒绝”测试）；
/// - 受限：说明设备策略限制，不提供自行开启入口。
///
/// 选图组件使用 `UIImagePickerController(sourceType: .photoLibrary)`，其受系统照片库权限约束，
/// 因此能真实产生“相册权限拒绝”分支（PHPicker 不需权限、无法覆盖该场景）。
/// 依赖 UIKit / Photos，仅适用于 iOS。**需要回到 Mac/真机验证**权限弹窗与拒绝分支。
struct PhotoPickerView: View {
    /// 选图成功回调。
    var onPicked: (UIImage) -> Void
    /// 图片读取失败回调（与用户主动取消严格区分）。
    var onFailure: (ImageAcquisitionError) -> Void
    /// 用户主动取消选择回调。
    var onCancel: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    @State private var status: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    /// 是否刚从“系统设置”返回，用于回到前台时刷新授权状态。
    @State private var isAwaitingSettingsReturn = false

    var body: some View {
        content
            .task {
                // iOS 17+ 在 sheet 转场期间弹出的系统权限弹窗可能被丢弃、
                // 回调不触发而卡在“正在请求权限”；稍作延迟等转场完成再请求。
                if status == .notDetermined {
                    try? await Task.sleep(nanoseconds: 350_000_000)
                }
                await requestAccessIfNeeded()
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active, isAwaitingSettingsReturn else { return }
                isAwaitingSettingsReturn = false
                status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch status {
        case .authorized, .limited:
            LibraryPicker(onPicked: onPicked, onFailure: onFailure, onCancel: onCancel)
        case .notDetermined:
            notice(
                icon: "photo.on.rectangle",
                title: "正在请求相册权限…",
                detail: "请在弹出的系统提示中允许访问照片。",
                showsSettingsButton: false
            )
        case .denied:
            notice(
                icon: "photo.badge.exclamationmark",
                title: "未获得相册权限",
                detail: "请在系统设置中允许本应用访问照片后重试。",
                showsSettingsButton: true
            )
        case .restricted:
            notice(
                icon: "lock.fill",
                title: "相册访问受限",
                detail: "此设备限制了照片访问，例如家长控制或设备管理策略，无法在此处自行开启。",
                showsSettingsButton: false
            )
        @unknown default:
            notice(
                icon: "photo.badge.exclamationmark",
                title: "相册不可用",
                detail: "暂时无法确定相册权限状态，请稍后重试。",
                showsSettingsButton: true
            )
        }
    }

    /// 统一的提示页：仅在确有必要时提供“前往设置”入口（如 `.denied`）。
    private func notice(icon: String, title: String, detail: String, showsSettingsButton: Bool) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                if showsSettingsButton {
                    Button("前往设置") { openAppSettings() }
                        .buttonStyle(.borderedProminent)
                }
                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
            }
        }
        .padding()
    }

    /// 首次进入时请求相册权限；已有结果则直接沿用系统状态，不重复弹窗。
    ///
    /// 用系统 async 版本请求权限；避免手动 `withCheckedContinuation` 在权限弹窗被抑制时
    /// 回调不触发、导致永久挂起“正在请求权限”。`PHAccessLevel` 没有 `.readOnly`，
    /// 能读取相册的只有 `.readWrite`（另有 `.addOnly` 仅用于写入）。
    private func requestAccessIfNeeded() async {
        guard status == .notDetermined else { return }
        status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    /// 打开本应用的系统设置页，但**不**关闭选择页；等待返回前台后再刷新授权。
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        isAwaitingSettingsReturn = true
        UIApplication.shared.open(url)
    }
}

/// `UIImagePickerController` 的 SwiftUI 封装，仅用于从照片库选择一张图片。
///
/// 与 `CameraPicker` 对称，`sourceType` 固定为 `.photoLibrary`；其行为受系统相册权限约束。
private struct LibraryPicker: UIViewControllerRepresentable {
    var onPicked: (UIImage) -> Void
    var onFailure: (ImageAcquisitionError) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPicked: onPicked, onFailure: onFailure, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        picker.mediaTypes = ["public.image"]
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onPicked: (UIImage) -> Void
        private let onFailure: (ImageAcquisitionError) -> Void
        private let onCancel: () -> Void

        init(
            onPicked: @escaping (UIImage) -> Void,
            onFailure: @escaping (ImageAcquisitionError) -> Void,
            onCancel: @escaping () -> Void
        ) {
            self.onPicked = onPicked
            self.onFailure = onFailure
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onPicked(image)
            } else {
                onFailure(.unreadableImage)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}

#Preview {
    PhotoPickerView(
        onPicked: { _ in },
        onFailure: { _ in },
        onCancel: {}
    )
}