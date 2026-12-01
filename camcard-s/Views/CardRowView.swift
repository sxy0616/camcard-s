import SwiftUI

/// 名片列表中的单行摘要视图：缩略图 + 姓名 + 公司/职位 + 首要电话。
///
/// 所有字段都可能为空，使用占位文本避免布局塌陷；待补录名片以橙色徽标提示。
struct CardRowView: View {
    let card: BusinessCard

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CardThumbnail(card: card, size: CGSize(width: 58, height: 42))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(displayName)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)

                    if card.recognitionStatus == .pending {
                        pendingBadge
                    }
                }

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let primaryPhone = card.primaryPhone, !primaryPhone.isEmpty {
                    Text(primaryPhone)
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var displayName: String {
        if let name = card.name, !name.isEmpty { return name }
        return card.recognitionStatus == .pending ? "未填写姓名" : "（未填写姓名）"
    }

    /// 公司 · 职位；缺一项时只显示另一项。
    private var subtitle: String? {
        let parts = [card.company, card.jobTitle]
            .compactMap { value -> String? in
                guard let value, !value.isEmpty else { return nil }
                return value
            }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var pendingBadge: some View {
        Text("待补录")
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(BrandTheme.pending.opacity(0.14))
            .foregroundStyle(BrandTheme.pending)
            .clipShape(Capsule())
    }
}

/// 名片缩略图：优先显示校正后的图片，无图时显示姓名首字渐变块。
struct CardThumbnail: View {
    let card: BusinessCard
    var size: CGSize = CGSize(width: 58, height: 42)

    var body: some View {
        Group {
            if let image = CardImageStore.load(from: card.processedImagePath ?? card.originalImagePath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    BrandTheme.avatarGradient
                    Text(initial)
                        .font(.system(size: min(size.width, size.height) * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 0.5)
        }
    }

    private var initial: String {
        guard let name = card.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
            return "名"
        }
        return String(name.prefix(1))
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
