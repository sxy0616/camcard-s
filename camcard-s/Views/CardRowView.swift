import SwiftUI

/// 名片列表中的单行摘要视图。
///
/// 展示姓名、公司、职位。所有字段都可能为空，使用合理的占位文本，避免布局塌陷。
/// 待识别（`pending`）名片以“待识别”徽标提示，说明字段尚未识别。
struct CardRowView: View {
    let card: BusinessCard

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(displayName)
                    .font(.headline)
                if card.recognitionStatus == .pending {
                    pendingBadge
                }
            }

            HStack(spacing: 6) {
                if let company = card.company, !company.isEmpty {
                    Text(company)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let jobTitle = card.jobTitle, !jobTitle.isEmpty {
                    Text("· \(jobTitle)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if let mobile = card.mobile, !mobile.isEmpty {
                Text(mobile)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    /// 姓名缺失时的占位。待识别名片显示“未命名名片”，由徽标提示其状态。
    private var displayName: String {
        if let name = card.name, !name.isEmpty {
            return name
        }
        return card.recognitionStatus == .pending ? "未命名名片" : "（未填写姓名）"
    }

    /// “待识别”状态徽标。
    private var pendingBadge: some View {
        Text("待识别")
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.orange.opacity(0.15))
            .foregroundStyle(.orange)
            .clipShape(Capsule())
    }
}

#Preview {
    List {
        CardRowView(card: PreviewSamples.cards[0])
        CardRowView(card: PreviewSamples.cards[1])
        CardRowView(card: PreviewSamples.cards[2])
        CardRowView(card: PreviewSamples.pendingCard)
    }
    .listStyle(.plain)
}
