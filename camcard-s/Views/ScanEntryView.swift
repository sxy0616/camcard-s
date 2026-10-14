import SwiftUI

/// 扫描入口页：提供“拍摄名片”与“从照片库导入”两条图片获取路径。
///
/// 本页只负责把用户的选择通过回调交给 `ScanFlowView`，自身不持有图片或权限状态。
struct ScanEntryView: View {
    /// 选择“拍摄名片”。
    var onCapture: () -> Void
    /// 选择“从照片库导入”。
    var onImport: () -> Void
    /// 取消并退出整个扫描流程。
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "viewfinder")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("扫描名片")
                    .font(.title2.weight(.semibold))
                Text("选择一种方式获取名片图片")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 12) {
                Button(action: onCapture) {
                    Label("拍摄名片", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityLabel("拍摄名片")

                Button(action: onImport) {
                    Label("从照片库导入", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityLabel("从照片库导入")
            }
            .padding(.top, 8)

            Spacer()
        }
        .padding(.horizontal, 24)
        .navigationTitle("扫描名片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消", action: onCancel)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ScanEntryView(onCapture: {}, onImport: {}, onCancel: {})
    }
}
