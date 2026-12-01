import SwiftUI
import UIKit

/// 名片边界检测与图像校正页：自动检测名片四边形边界、可视化叠画，并支持四点手动拖拽微调，
/// 确认后做透视校正，把摆正后的图片交给后续 OCR。
///
/// 数据来源于 `ScanFlowModel`；本页产生透视校正后的 `UIImage`，通过 `onConfirm` 回传，
/// 具体应将校正图的本地路径写入 `BusinessCard.processedImagePath`（由上层流程负责）。
struct CardDetectionView: View {
    let model: ScanFlowModel
    let detectionService: CardDetectionService
    /// 校正完成，携带摆正后的图片。未检测到边界时按整图确认；校正失败时不会静默回退。
    var onConfirm: (UIImage) -> Void
    /// 重新拍摄。
    var onRetake: () -> Void
    /// 重新从照片库选择。
    var onReselect: () -> Void

    /// 检测执行状态。
    private enum Phase {
        case detecting
        case detected
        case notFound
        case failed
    }

    @State private var phase: Phase = .detecting
    @State private var boundary: CardBoundary = .fullImage
    /// 透视校正返回空图时的提示。
    @State private var showCorrectionFailure = false

    private let backdrop = Color(red: 15 / 255, green: 17 / 255, blue: 22 / 255)

    var body: some View {
        VStack(spacing: 0) {
            imageAndOverlay
            controlBar
        }
        .background(backdrop)
        .navigationTitle("边界校正")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(backdrop, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task { await detect() }
        .alert("校正失败", isPresented: $showCorrectionFailure) {
            Button("重新检测") {
                Task { await detect() }
            }
            Button("仍然使用原图") {
                if let image = model.image { onConfirm(image) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("系统未能完成透视校正。你可以重新检测边界，或保留原图继续识别。")
        }
    }

    // MARK: - 图片与边界叠画

    private var imageAndOverlay: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image = model.image {
                GeometryReader { geo in
                    let displayRect = Self.aspectFitRect(
                        imageSize: image.size,
                        in: geo.size
                    )
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: displayRect.width, height: displayRect.height)
                            .position(
                                x: displayRect.midX + geo.frame(in: .local).minX,
                                y: displayRect.midY + geo.frame(in: .local).minY
                            )

                        if phase == .detected {
                            boundaryOverlay(in: displayRect)
                        }
                    }
                }
            } else {
                ContentUnavailableView("未获取到图片", systemImage: "photo")
                    .foregroundStyle(.white)
            }

            if phase == .detecting {
                VStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("正在检测名片边界…")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(20)
                .background(.black.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    /// 绘制边界四边形 + 四个可拖拽角点手柄。
    private func boundaryOverlay(in rect: CGRect) -> some View {
        let points = [
            map(boundary.topLeft, in: rect),
            map(boundary.topRight, in: rect),
            map(boundary.bottomRight, in: rect),
            map(boundary.bottomLeft, in: rect),
        ]

        return ZStack {
            Path { path in
                path.move(to: points[0])
                for point in points.dropFirst() {
                    path.addLine(to: point)
                }
                path.closeSubpath()
            }
            .stroke(BrandTheme.blue, style: StrokeStyle(lineWidth: 2.5))

            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                cornerHandle(at: point) { newLocation in
                    updateCorner(at: index, to: newLocation, in: rect)
                }
            }
        }
    }

    private func cornerHandle(
        at point: CGPoint,
        onDrag: @escaping (CGPoint) -> Void
    ) -> some View {
        Circle()
            .fill(BrandTheme.blue)
            .frame(width: 24, height: 24)
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
            .position(point)
            .gesture(
                DragGesture()
                    .onChanged { value in onDrag(value.location) }
            )
    }

    // MARK: - 控制栏

    private var controlBar: some View {
        VStack(spacing: 10) {
            statusText

            Button {
                applyAndConfirm()
            } label: {
                Label("完成校正", systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(BrandTheme.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(model.image == nil || phase == .detecting)
            .opacity(model.image == nil || phase == .detecting ? 0.5 : 1)

            HStack(spacing: 10) {
                Button {
                    Task { await detect() }
                } label: {
                    Text("重新检测")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(phase == .detecting)

                Button(action: onRetake) {
                    Text("重新拍摄")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Button(action: onReselect) {
                    Text("重新选择")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(backdrop)
    }

    private var statusText: some View {
        Text(statusMessage)
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.65))
            .multilineTextAlignment(.center)
    }

    private var statusMessage: String {
        switch phase {
        case .detecting:
            return "正在自动检测名片边界，可稍后手动微调。"
        case .detected:
            return "已检测到名片边界，可拖动四角微调。"
        case .notFound:
            return "未检测到清晰边界，将按整图处理，也可拖动四角手动框选。"
        case .failed:
            return "检测失败，可重新检测或手动框选。"
        }
    }

    // MARK: - 逻辑

    /// 执行一次边界检测。
    private func detect() async {
        guard let image = model.image else { return }
        phase = .detecting
        do {
            if let found = try await detectionService.detectBoundary(in: image) {
                boundary = found
                phase = .detected
            } else {
                boundary = .fullImage
                phase = .notFound
            }
        } catch {
            boundary = .fullImage
            phase = .failed
        }
    }

    /// 确认并做透视校正；未检测到边界时按整图继续，校正返回空图时提示用户而不是静默回退。
    private func applyAndConfirm() {
        guard let image = model.image else { return }
        if phase == .detected, boundary != .fullImage {
            guard let corrected = detectionService.correctedImage(from: image, boundary: boundary) else {
                showCorrectionFailure = true
                return
            }
            onConfirm(corrected)
        } else {
            onConfirm(image)
        }
    }

    /// 更新某个角点的归一化坐标。
    private func updateCorner(at index: Int, to location: CGPoint, in rect: CGRect) {
        guard rect.width > 0, rect.height > 0 else { return }
        let normalized = CGPoint(
            x: min(max((location.x - rect.minX) / rect.width, 0), 1),
            y: min(max((location.y - rect.minY) / rect.height, 0), 1)
        )
        switch index {
        case 0: boundary.topLeft = normalized
        case 1: boundary.topRight = normalized
        case 2: boundary.bottomRight = normalized
        case 3: boundary.bottomLeft = normalized
        default: break
        }
        // 手动微调后即视为“有边界”。
        if phase == .notFound || phase == .failed {
            phase = .detected
        }
    }

    // MARK: - 坐标映射

    /// 归一化坐标（原点左上）→ 显示矩形内坐标。
    private func map(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
    }

    /// 计算图片在容器内等比缩放（aspect-fit）后的居中矩形。
    static func aspectFitRect(imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              container.width > 0, container.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let scale = min(container.width / imageSize.width, container.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (container.width - size.width) / 2,
            y: (container.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
    }
}

#Preview {
    NavigationStack {
        let model = ScanFlowModel()
        model.setImage(UIImage(systemName: "person.crop.square")!)
        return CardDetectionView(
            model: model,
            detectionService: VisionCardDetectionService(),
            onConfirm: { _ in },
            onRetake: {},
            onReselect: {}
        )
    }
}