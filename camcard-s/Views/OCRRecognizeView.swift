import SwiftUI
import UIKit

/// OCR 识别结果页：对**校正后**的名片图片执行文字识别，展示**原始文本**，并进入人工校正。
///
/// 本阶段只产出 OCR 原始文本（`BusinessCard.ocrRawText`），字段解析与人工校正在下一页进行。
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                previewImage
                resultSection
            }
            .padding(16)
        }
        .background(BrandTheme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomAction }
        .navigationTitle("识别结果")
        .navigationBarTitleDisplayMode(.inline)
        .task { await runOCR() }
    }

    // MARK: - 子视图

    @ViewBuilder
    private var previewImage: some View {
        if let image = model.imageForRecognition {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 170)
                .frame(maxWidth: .infinity)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 5)
        }
    }

    @ViewBuilder
    private var resultSection: some View {
        switch phase {
        case .running:
            VStack(spacing: 14) {
                ProgressView()
                    .tint(BrandTheme.blue)
                    .scaleEffect(1.2)
                Text("正在识别名片文字…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("识别在设备端完成，图片不会上传")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
            .brandCard()

        case .success(let text) where text.isEmpty:
            VStack(spacing: 10) {
                Image(systemName: "text.magnifyingglass")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(.tertiary)
                Text("未识别到文字")
                    .font(.headline)
                Text("可能是图片过暗或没有可读文字。你可以重新识别，或直接手动填写。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("重新识别") {
                    Task { await runOCR() }
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .brandCard()

        case .success(let text):
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("OCR 原始文本", systemImage: "doc.text")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(text.count) 字")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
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
                .frame(maxHeight: 260)
                .padding(12)
                .background(BrandTheme.background)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text("下一步会把文字解析为联系人字段，你可以逐项检查与修改。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .brandCard()

        case .failure:
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(.orange)
                Text("识别失败")
                    .font(.headline)
                Text("请重试，或直接手动填写联系人信息。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("重试") {
                    Task { await runOCR() }
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .brandCard()
        }
    }

    private var bottomAction: some View {
        Button(action: continueToCorrection) {
            Text(primaryButtonTitle)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(BrandTheme.blue)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(model.image == nil || isRunning)
        .opacity(model.image == nil || isRunning ? 0.5 : 1)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
    }

    private var primaryButtonTitle: String {
        if case .success(let text) = phase, text.isEmpty {
            return "跳过识别，手动填写"
        }
        return "下一步"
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
        guard let image = model.imageForRecognition else { return }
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
