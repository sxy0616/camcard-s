import SwiftUI
import PhotosUI
import UIKit

/// 照片选择页：基于 `PHPickerViewController` 从照片库导入一张图片。
///
/// 设计说明：`PHPicker` 在系统独立进程中运行，按 Apple 现行设计**无需照片库访问权限**，
/// 因此这里没有“相册权限拒绝”分支。若课程验收明确要求相册权限弹窗/拒绝路径，
/// 需改用 `UIImagePickerController(sourceType: .photoLibrary)` 并补充
/// `NSPhotoLibraryUsageDescription`（本期未采用，原因见交付说明）。
///
/// **需要回到 Mac 验证**：真机/模拟器上的照片选择交互、读取失败与取消的区分。
struct PhotoPickerView: UIViewControllerRepresentable {
    /// 选图成功回调。
    var onPicked: (UIImage) -> Void
    /// 图片读取失败回调（与用户主动取消严格区分）。
    var onFailure: (ImageAcquisitionError) -> Void
    /// 用户主动取消选择回调。
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPicked: onPicked, onFailure: onFailure, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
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

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            // 空结果代表用户主动取消，属于取消而非错误。
            guard let provider = results.first?.itemProvider else {
                onCancel()
                return
            }
            // 提供了选择但无法按图片读取：属于真实失败。
            guard provider.canLoadObject(ofClass: UIImage.self) else {
                onFailure(.unreadableImage)
                return
            }

            provider.loadObject(ofClass: UIImage.self) { object, error in
                DispatchQueue.main.async {
                    if let image = object as? UIImage {
                        self.onPicked(image)
                    } else if let error {
                        self.onFailure(.loadFailed(underlying: error))
                    } else {
                        self.onFailure(.unreadableImage)
                    }
                }
            }
        }
    }
}
