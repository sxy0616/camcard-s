import SwiftUI
import UIKit

/// 图片预览页：深色背景凸出名片主体，提供确认 / 重新获取 / 取消。
///
/// 图片来自 `ScanFlowModel`；本页不修改图片内容，也不产生任何识别结果。
struct CardImagePreviewView: View {
    let model: ScanFlowModel
    /// 确认当前图片，进入检测页。
    var onConfirm: () -> Void
    /// 重新拍摄。
    var onRetake: () -> Void
    /// 重新从照片库选择。
    var onReselect: () -> Void
    /// 取消并退出整个扫描流程。
    var onCancel: () -> Void

    private let backdrop = Color(red: 15 / 255, green: 17 / 255, blue: 22 / 255)

    var body: some View {
        ZStack {
            backdrop.ignoresSafeArea()

            VStack(spacing: 14) {
                Spacer(minLength: 12)

                imageArea

                Text("确认名片完整、清晰，且文字方向正确")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 96)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .navigationTitle("确认名片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(backdrop, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消", action: onCancel)
                    .foregroundStyle(.white)
            }
        }
    }

    @ViewBuilder
    private var imageArea: some View {
        if let image = model.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
                .accessibilityLabel("名片图片预览")
        } else {
            VStack(spacing: 10) {
                Image(systemName: "photo")
                    .font(.system(size: 40, weight: .light))
                Text("未获取到图片")
                    .font(.subheadline)
            }
            .foregroundStyle(.white.opacity(0.6))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var actionBar: some View {
        VStack(spacing: 12) {
            Button(action: onConfirm) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("使用这张名片")
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(BrandTheme.blue)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .accessibilityLabel("确认图片")

            HStack(spacing: 12) {
                Button(action: onRetake) {
                    Label("重新拍摄", systemImage: "camera")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Button(action: onReselect) {
                    Label("重新选择", systemImage: "photo.on.rectangle")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial, ignoresSafeAreaEdges: .bottom)
    }
}
