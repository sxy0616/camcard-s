import SwiftUI

/// 名片详情页：展示结构化字段、标签、备注、创建时间。
///
/// 本阶段只读展示，编辑/删除/拨号/邮件/网站跳转留待后续阶段。
struct CardDetailView: View {
    let card: BusinessCard
    let store: CardStore

    var body: some View {
        Form {
            sectionBasic
            sectionContact
            sectionTags
            sectionNotes
            sectionMeta
        }
        .navigationTitle(card.name?.isEmpty == false ? card.name! : "名片详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 基本信息分区

    private var sectionBasic: some View {
        Section("基本信息") {
            fieldRow(title: "姓名", value: card.name)
            fieldRow(title: "公司", value: card.company)
            fieldRow(title: "职位", value: card.jobTitle)
        }
    }

    // MARK: - 联系方式分区

    private var sectionContact: some View {
        Section("联系方式") {
            fieldRow(title: "手机", value: card.mobile)
            fieldRow(title: "办公电话", value: card.phone)
            fieldRow(title: "邮箱", value: card.email)
            fieldRow(title: "网站", value: card.website)
            fieldRow(title: "地址", value: card.address)
        }
    }

    // MARK: - 标签分区

    private var sectionTags: some View {
        Section("标签") {
            if card.tags.isEmpty {
                Text("未添加标签")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            } else {
                FlowTags(tags: card.tags)
            }
        }
    }

    // MARK: - 备注分区

    private var sectionNotes: some View {
        Section("备注") {
            if let notes = card.notes, !notes.isEmpty {
                Text(notes)
            } else {
                Text("无备注")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            }
        }
    }

    // MARK: - 元信息分区

    private var sectionMeta: some View {
        Section("元信息") {
            HStack {
                Text("创建时间")
                Spacer()
                Text(card.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 通用字段行

    /// 统一处理空字段：不编造内容，显示"未填写"次级文本。
    @ViewBuilder
    private func fieldRow(title: String, value: String?) -> some View {
        let display = (value?.isEmpty == false ? value! : nil)
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            if let display {
                Text(display)
                    .textSelection(.enabled)
            } else {
                Text("未填写")
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
    }
}

/// 详情页中标签的简单横向流式排列（自适应换行）。
private struct FlowTags: View {
    let tags: [String]

    var body: some View {
        let rows = chunk(tags, maxPerRow: 3)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { tag in
                        Text(tag)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.12))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func chunk(_ array: [String], maxPerRow: Int) -> [[String]] {
        stride(from: 0, to: array.count, by: maxPerRow).map {
            Array(array[$0..<min($0 + maxPerRow, array.count)])
        }
    }
}

#Preview {
    NavigationStack {
        CardDetailView(card: PreviewSamples.cards[0], store: CardStore())
    }
}
