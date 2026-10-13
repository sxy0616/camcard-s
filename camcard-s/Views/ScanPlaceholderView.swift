import SwiftUI

/// 扫描名片的占位入口页。
///
/// 本阶段（W2 软件骨架）尚未实现真实的相机调用与图片导入，
/// 此视图仅作为流程入口的清晰"待开发"提示，避免假装已实现。
struct ScanPlaceholderView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "viewfinder")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("扫描名片")
                    .font(.headline)
                Text("该功能将在下一阶段实现：相机拍摄、相册导入、名片区域检测与图像校正。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)

            Button("关闭") { dismiss() }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

#Preview {
    ScanPlaceholderView()
}
