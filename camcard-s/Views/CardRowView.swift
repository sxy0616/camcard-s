import SwiftUI

/// 名片列表中的单行摘要：圆形头像 + 姓名 + 职位 + 公司 + 行尾“…”菜单。
///
/// 所有字段都可能为空，使用占位文本避免布局塌陷；待补录名片以橙色徽标提示。
struct CardRowView: View {
    let card: BusinessCard
    /// 管理模式下行尾显示删除按钮。
    var isManaging: Bool = false
    /// 点击行主体（进入详情）。
    var onOpen: () -> Void = {}
    /// 管理模式点击删除；为 `nil` 时不显示删除按钮。
    var onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    CardAvatar(card: card, size: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(displayName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if card.recognitionStatus == .pending {
                                pendingBadge
                            }
                        }

                        if let jobTitle {
                            Text(jobTitle)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        if let company {
                            Text(company)
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isManaging, let onDelete {
                Button(action: onDelete) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("删除名片")
            } else {
                moreMenu
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var moreMenu: some View {
        Menu {
            Button {
                onOpen()
            } label: {
                Label("查看详情", systemImage: "person.text.rectangle")
            }
            if let onDelete {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("删除名片", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 30, height: 30)
                .background(BrandTheme.background)
                .clipShape(Capsule())
        }
        .accessibilityLabel("更多操作")
    }

    private var displayName: String {
        if let name = card.name, !name.isEmpty { return name }
        return card.recognitionStatus == .pending ? "未填写姓名" : "（未填写姓名）"
    }

    private var jobTitle: String? {
        guard let value = card.jobTitle, !value.isEmpty else { return nil }
        return value
    }

    private var company: String? {
        guard let value = card.company, !value.isEmpty else { return nil }
        return value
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

/// 圆形名片头像：优先显示名片图片，无图时显示姓名首字渐变块。
struct CardAvatar: View {
    let card: BusinessCard
    var size: CGFloat = 44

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
                        .font(.system(size: size * 0.4, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            Circle()
                .stroke(Color.black.opacity(0.05), lineWidth: 0.5)
        }
    }

    private var initial: String {
        guard let name = card.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
            return "名"
        }
        return String(name.prefix(1))
    }
}

/// 矩形名片缩略图，用于需要展示整张名片的场景。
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
    VStack(spacing: 0) {
        CardRowView(card: PreviewSamples.cards[0], onOpen: {}, onDelete: {})
        CardRowView(card: PreviewSamples.cards[1], isManaging: true, onOpen: {}, onDelete: {})
        CardRowView(card: PreviewSamples.pendingCard, onOpen: {}, onDelete: {})
    }
}
