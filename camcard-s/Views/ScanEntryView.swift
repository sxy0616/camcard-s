import SwiftUI

/// 扫描入口页：深色取景风格，提供“拍摄名片”与“从照片库导入”两条路径。
///
/// 本页只负责把用户的选择通过回调交给 `ScanFlowView`，自身不持有图片或权限状态。
struct ScanEntryView: View {
    /// 选择“拍摄名片”。
    var onCapture: () -> Void
    /// 选择“从照片库导入”。
    var onImport: () -> Void
    /// 取消并退出整个扫描流程。
    var onCancel: () -> Void

    private let backdrop = Color(red: 17 / 255, green: 20 / 255, blue: 26 / 255)

    var body: some View {
        ZStack {
            backdrop.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                cardFrame
                    .frame(maxWidth: 280)
                    .aspectRatio(BrandTheme.cardAspectRatio, contentMode: .fit)

                VStack(spacing: 6) {
                    Text("扫描名片")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("将名片放入取景框，自动识别联系人信息")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    Button(action: onCapture) {
                        Label("拍摄名片", systemImage: "camera.fill")
                            .font(.headline)
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityLabel("拍摄名片")

                    Button(action: onImport) {
                        Label("从照片库导入", systemImage: "photo.on.rectangle")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityLabel("从照片库导入")
                }
                .padding(.top, 4)

                Spacer()
            }
            .padding(.horizontal, 28)
        }
        .navigationTitle("")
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

    /// 名片取景框：四角高亮 + 中间取景图标，模拟相机取景。
    private var cardFrame: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                }

            CornerBrackets()
                .stroke(BrandTheme.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))

            Image(systemName: "viewfinder")
                .font(.system(size: 40, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.5))
        }
    }
}

/// 取景框四角。
private struct CornerBrackets: Shape {
    var length: CGFloat = 26
    var radius: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + radius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))

        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + radius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))

        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))

        path.move(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - length))

        return path
    }
}

#Preview {
    NavigationStack {
        ScanEntryView(onCapture: {}, onImport: {}, onCancel: {})
    }
}
