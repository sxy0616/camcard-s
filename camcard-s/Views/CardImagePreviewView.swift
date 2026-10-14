import SwiftUI
import UIKit

/// 图片预览页：统一展示拍摄或导入得到的图片，并提供确认 / 重新获取 / 取消。
///
/// 图片来自 `ScanFlowModel`；本页不修改图片内容，也不产生任何识别结果。
struct CardImagePreviewView: View {
    let model: ScanFlowModel
    /// 确认当前图片，进入检测占位页。
    var onConfirm: () -> Void
    /// 重新拍摄。
    var onRetake: () -> Void
    /// 重新从照片库选择。
    var onReselect: () -> Void
    /// 取消并退出整个扫描流程。
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            imageArea
            actionBar
        }
        .navigationTitle("确认名片图片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消", action: onCancel)
            }
        }
    }

    @ViewBuilder
    private var imageArea: some View {
        if let image = model.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
                .accessibilityLabel("名片图片预览")
        } else {
            ContentUnavailableView("未获取到图片", systemImage: "photo")
        }
    }

    private var actionBar: some View {
        VStack(spacing: 12) {
            Button(action: onConfirm) {
                Text("确认")
                    .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityLabel("确认图片")

            HStack(spacing: 12) {
                Button(action: onRetake) {
                    Text("重新拍摄")
                        .frame(maxWidth: .infinity, minHeight: 24)
                }
                .buttonStyle(.bordered)

                Button(action: onReselect) {
                    Text("重新选择")
                        .frame(maxWidth: .infinity, minHeight: 24)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.bar)
    }
}
