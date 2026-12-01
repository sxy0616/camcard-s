import SwiftUI
import UIKit

/// 扫描取景页：仿名片全能王相机界面——顶部关闭/手电筒/镜头/设置，
/// 中部青色四角名片框与扫描光带，底部相册、快门、张数与拍摄模式。
///
/// 本页只负责把用户的选择通过回调交给 `ScanFlowView`，自身不持有图片或权限状态。
/// 模拟器等无相机环境下，快门自动降级为相册导入。
struct ScanEntryView: View {
    /// 当前名片夹中的名片数量，用于右下角张数提示。
    var cardCount: Int = 0
    /// 选择“拍摄名片”。
    var onCapture: () -> Void
    /// 选择“从照片库导入”。
    var onImport: () -> Void
    /// 取消并退出整个扫描流程。
    var onCancel: () -> Void

    @State private var hintText: String?
    @State private var selectedMode: ScanMode = .single

    private let backdrop = LinearGradient(
        colors: [
            Color(red: 44 / 255, green: 48 / 255, blue: 56 / 255),
            Color(red: 18 / 255, green: 20 / 255, blue: 26 / 255)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 当前环境是否具备可用相机（模拟器返回 false）。
    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        ZStack {
            backdrop.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 16)
                viewfinder
                Spacer(minLength: 16)
                bottomPanel
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert(
            "提示",
            isPresented: Binding(
                get: { hintText != nil },
                set: { if !$0 { hintText = nil } }
            )
        ) {
            Button("好", role: .cancel) { hintText = nil }
        } message: {
            Text(hintText ?? "")
        }
    }

    // MARK: - 顶部控制

    private var topBar: some View {
        HStack {
            circleButton("xmark", accessibility: "关闭扫描") {
                onCancel()
            }

            Spacer()

            HStack(spacing: 10) {
                circleButton("flashlight.off.fill", accessibility: "手电筒") {
                    hintText = "当前使用系统相机拍摄，手电筒请在系统相机界面内开启。"
                }
                circleButton("arrow.triangle.2.circlepath.camera", accessibility: "切换镜头") {
                    hintText = "当前使用系统相机拍摄，镜头切换请在系统相机界面内操作。"
                }
                circleButton("gearshape", accessibility: "扫描设置") {
                    hintText = "当前版本支持单张拍摄与相册导入，连续/多张拍摄将在后续版本开放。"
                }
            }
        }
    }

    private func circleButton(_ systemImage: String, accessibility: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.16))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    // MARK: - 取景框

    private var viewfinder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.035))

            ghostCard
                .padding(.horizontal, 28)
                .padding(.vertical, 26)

            CornerBrackets(length: 34, radius: 12)
                .stroke(
                    BrandTheme.scanAccent,
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: BrandTheme.scanAccent.opacity(0.35), radius: 4)

            scanBeam
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(BrandTheme.cardAspectRatio, contentMode: .fit)
    }

    /// 扫描光带：细高亮线 + 上下渐隐光晕，位置落在名片下半部。
    private var scanBeam: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: proxy.size.height * 0.55)

                ZStack {
                    LinearGradient(
                        colors: [.clear, BrandTheme.scanAccent.opacity(0.16), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 22)

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, BrandTheme.scanAccent, .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 2)
                        .shadow(color: BrandTheme.scanAccent.opacity(0.85), radius: 6)
                }

                Spacer()
            }
        }
        .allowsHitTesting(false)
    }

    /// 取景框内的名片轮廓，帮助用户把名片对准扫描区域。
    private var ghostCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color.white.opacity(0.26))
                    .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(Color.white.opacity(0.42)).frame(width: 78, height: 8)
                    Capsule().fill(Color.white.opacity(0.20)).frame(width: 118, height: 6)
                }
            }
            Capsule().fill(Color.white.opacity(0.14)).frame(height: 7)
            Capsule().fill(Color.white.opacity(0.14)).frame(height: 7)
            Capsule().fill(Color.white.opacity(0.14)).frame(width: 160, height: 7)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.09), lineWidth: 1)
                }
        }
    }

    // MARK: - 底部操作

    private var bottomPanel: some View {
        VStack(spacing: 18) {
            modeSelector

            HStack(alignment: .center) {
                galleryButton

                Spacer()

                shutterButton

                Spacer()

                countLabel
                    .frame(width: 64, alignment: .trailing)
            }

            if !isCameraAvailable {
                Text("当前环境无相机，点击快门将从相册导入")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.bottom, 10)
    }

    private var modeSelector: some View {
        HStack(spacing: 22) {
            ForEach(ScanMode.allCases) { mode in
                Button {
                    select(mode)
                } label: {
                    VStack(spacing: 4) {
                        Text(mode.title)
                            .font(.system(size: 13, weight: selectedMode == mode ? .semibold : .regular))
                            .foregroundStyle(selectedMode == mode ? .white : .white.opacity(0.55))
                        Capsule()
                            .fill(selectedMode == mode ? Color.white : Color.clear)
                            .frame(width: 18, height: 2)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func select(_ mode: ScanMode) {
        if mode == .single {
            selectedMode = mode
        } else {
            hintText = "当前版本支持单张拍摄与相册导入，连续/多张拍摄将在后续版本开放。"
        }
    }

    private var galleryButton: some View {
        Button(action: onImport) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.14))
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.25), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("从相册导入")
    }

    private var shutterButton: some View {
        Button {
            if isCameraAvailable {
                onCapture()
            } else {
                onImport()
            }
        } label: {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.9), lineWidth: 4)
                    .frame(width: 76, height: 76)
                Circle()
                    .fill(Color.white)
                    .frame(width: 62, height: 62)
            }
            .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCameraAvailable ? "拍摄名片" : "从相册导入名片")
    }

    private var countLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 11))
            Text("\(cardCount)张")
                .font(.system(size: 13))
        }
        .foregroundStyle(.white.opacity(0.8))
    }
}

/// 拍摄模式。当前版本仅单张拍摄可用，其余模式给出说明。
private enum ScanMode: String, CaseIterable, Identifiable {
    case continuous
    case multiple
    case single

    var id: String { rawValue }

    var title: String {
        switch self {
        case .continuous: return "连续拍摄"
        case .multiple: return "多张拍摄"
        case .single: return "单张拍摄"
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
        ScanEntryView(cardCount: 5, onCapture: {}, onImport: {}, onCancel: {})
    }
}
