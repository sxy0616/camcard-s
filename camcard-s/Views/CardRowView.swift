import SwiftUI

/// 名片列表中的单行摘要视图。
///
/// 展示姓名、公司、职位。所有字段都可能为空，使用合理的占位文本，避免布局塌陷。
struct CardRowView: View {
    let card: BusinessCard

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(card.name?.isEmpty == false ? card.name! : "（未填写姓名）")
                .font(.headline)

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
}

#Preview {
    List {
        CardRowView(card: PreviewSamples.cards[0])
        CardRowView(card: PreviewSamples.cards[1])
        CardRowView(card: PreviewSamples.cards[2])
    }
    .listStyle(.plain)
}
