import SwiftUI
import UIKit

/// OCR 识别结果页：对已确认的名片图片执行文字识别，展示**原始文本**，并进入人工校正。
///
/// 本阶段只产出 OCR 原始文本（`BusinessCard.ocrRawText`），字段解析与人工校正在下一页进行。
/// 名片区域检测与透视/方向校正尚未实现，因此这里直接对整张图识别，不伪装已完成校正。
struct OCRRecognizeView: View {
    let model: ScanFlowModel
    let ocrService: OCRService
    /// 识别完成后进入人工校正，回传 OCR 原始文本。
    var onContinue: (String) -> Void

    /// OCR 执行状态。
    private enum Phase {
        case running
        case success(String)
        case failure
    }

    @State private var phase: Phase = .running

    var body: some View {
        VStack(spacing: 16) {
            previewImage
            resultSection
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .navigationTitle("OCR 识别")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("继续", action: continueToCorrection)
                    .disabled(model.image == nil || isRunning)
            }
        }
        .task { await runOCR() }
    }

    // MARK: - 子视图

    @ViewBuilder
    private var previewImage: some View {
        if let image = model.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 180)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.secondary.opacity(0.3))
                }
        }
    }

    @ViewBuilder
    private var resultSection: some View {
        switch phase {
        case .running:
            VStack(spacing: 10) {
                ProgressView()
                Text("正在识别名片文字…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)

        case .success(let text) where text.isEmpty:
            Label("未识别到文字，可稍后重试或手动填写。", systemImage: "text.magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.vertical, 16)

        case .success(let text):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("OCR 原始文本")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button("重新识别") {
                        Task { await runOCR() }
                    }
                    .font(.footnote)
                }
                ScrollView {
                    Text(text)
                        .font(.callout)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 240)
                .padding(12)
                .background(Color.secondary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

        case .failure:
            VStack(spacing: 10) {
                Label("识别失败", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("重试") {
                    Task { await runOCR() }
                }
                .buttonStyle(.bordered)
            }
            .padding(.vertical, 16)
        }
    }

    // MARK: - 逻辑

    /// 当前已得到的 OCR 原始文本；未完成时为 ""。
    private var currentRawText: String {
        if case .success(let text) = phase { return text }
        return ""
    }

    private var isRunning: Bool {
        if case .running = phase { return true }
        return false
    }

    /// 执行（或重试）OCR。
    private func runOCR() async {
        guard let image = model.image else { return }
        phase = .running
        do {
            let text = try await ocrService.recognizeText(in: image)
            phase = .success(text)
        } catch {
            phase = .failure
        }
    }

    /// 进入人工校正。OCR 失败时也允许继续（rawText 为空，用户手动填写）。
    private func continueToCorrection() {
        onContinue(currentRawText)
    }
}
