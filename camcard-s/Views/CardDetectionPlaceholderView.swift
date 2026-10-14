import SwiftUI
import UIKit

/// 名片检测占位页：确认图片后的“下一阶段”入口。
///
/// 本阶段不实现任何边界检测、透视/方向校正或裁剪，仅如实告知用户后续步骤，
/// 不伪装已经完成识别。
struct CardDetectionPlaceholderView: View {
    let model: ScanFlowModel
    /// 完成并退出整个扫描流程。
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            if let image = model.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.secondary.opacity(0.3))
                    }
            }

            Image(systemName: "rectangle.dashed")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("图片已确认")
                    .font(.headline)
                Text("下一阶段进行名片区域检测和图像校正。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .navigationTitle("下一步")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成", action: onDone)
            }
        }
    }
}
