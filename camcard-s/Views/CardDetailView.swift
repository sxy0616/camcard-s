import SwiftUI

/// 名片详情页：展示结构化字段、标签、备注，并支持编辑、删除、拨号/邮件/网站跳转与 vCard 导出。
///
/// 数据从 `CardStore` 实时查询（以 `card.id` 为准），确保编辑后详情页能立即刷新。
struct CardDetailView: View {
    /// 初始名片引用（用于定位 id）。
    let card: BusinessCard
    let store: CardStore

    @Environment(\.dismiss) private var dismiss

    @State private var showEdit = false
    @State private var showDeleteConfirmation = false
    @State private var showTagAdd = false
    @State private var newTagName = ""

    var body: some View {
        Group {
            if let current = currentCard {
                form(for: current)
            } else {
                ContentUnavailableView("名片已删除", systemImage: "person.crop.square.badge.xmark")
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showEdit = true
                } label: {
                    Label("编辑", systemImage: "square.and.pencil")
                }
                Button {
                    showDeleteConfirmation = true
                } label: {
                    Label("删除", systemImage: "trash")
                }
                .foregroundStyle(.red)
            }
        }
        .navigationDestination(isPresented: $showEdit) {
            if let current = currentCard {
                CardEditView(card: current, store: store)
            }
        }
        .confirmationDialog("确定删除这张名片吗？", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("删除名片", role: .destructive) {
                if let current = currentCard {
                    store.delete(current)
                }
                dismiss()
            }
            Button("取消", role: .cancel) {}
        }
        .alert("添加标签", isPresented: $showTagAdd) {
            TextField("标签名", text: $newTagName)
            Button("添加") {
                if let current = currentCard {
                    store.addTag(newTagName, to: current)
                }
                newTagName = ""
            }
            Button("取消", role: .cancel) { newTagName = "" }
        }
    }

    // MARK: - 数据

    /// 从 store 实时取最新名片，保证编辑后刷新。
    private var currentCard: BusinessCard? {
        store.cards.first { $0.id == card.id }
    }

    private var title: String {
        if let name = currentCard?.name, !name.isEmpty { return name }
        return "名片详情"
    }

    // MARK: - 表单

    @ViewBuilder
    private func form(for card: BusinessCard) -> some View {
        Form {
            if card.recognitionStatus == .pending {
                pendingBanner(for: card)
            }
            imageSection(for: card)
            basicSection(for: card)
            contactSection(for: card)
            tagsSection(for: card)
            notesSection(for: card)
            exportSection(for: card)
            metaSection(for: card)
        }
    }

    /// 展示原始名片与校正后的名片图片；可点击放大查看。
    private func imageSection(for card: BusinessCard) -> some View {
        let original = CardImageStore.load(from: card.originalImagePath)
        let processed = CardImageStore.load(from: card.processedImagePath)
        guard original != nil || processed != nil else { return AnyView(EmptyView()) }
        return AnyView(
            Section("名片图片") {
                if let original {
                    NavigationLink {
                        zoomableImage(original)
                    } label: {
                        Label("查看原始名片", systemImage: "photo.on.rectangle")
                    }
                }
                if let processed {
                    NavigationLink {
                        zoomableImage(processed)
                    } label: {
                        Label("查看校正后名片", systemImage: "crop.rotate")
                    }
                }
            }
        )
    }

    /// 全屏查看图片（可缩放）。
    private func zoomableImage(_ image: UIImage) -> some View {
        ZoomableImageView(image: image)
            .navigationTitle("名片")
            .navigationBarTitleDisplayMode(.inline)
            .ignoresSafeArea(edges: .bottom)
    }

    private func pendingBanner(for card: BusinessCard) -> some View {
        Section {
            Label {
                Text("此名片尚未识别，联系人字段将在后续 OCR 与人工校正中补全。")
                    .font(.subheadline)
            } icon: {
                Image(systemName: "hourglass")
            }
            .foregroundStyle(.orange)
        }
    }

    private func basicSection(for card: BusinessCard) -> some View {
        Section("基本信息") {
            fieldRow(title: "姓名", value: card.name)
            fieldRow(title: "公司", value: card.company)
            fieldRow(title: "职位", value: card.jobTitle)
        }
    }

    private func contactSection(for card: BusinessCard) -> some View {
        Section("联系方式") {
            fieldRow(title: "手机", value: card.mobile, url: Self.telURL(card.mobile))
            fieldRow(title: "办公电话", value: card.phone, url: Self.telURL(card.phone))
            fieldRow(title: "邮箱", value: card.email, url: Self.mailURL(card.email))
            fieldRow(title: "网站", value: card.website, url: Self.webURL(card.website))
            fieldRow(title: "地址", value: card.address)
        }
    }

    private func tagsSection(for card: BusinessCard) -> some View {
        Section("标签") {
            if card.tags.isEmpty {
                Text("未添加标签")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            } else {
                ForEach(card.tags, id: \.self) { tag in
                    HStack {
                        Text(tag)
                        Spacer()
                        Button {
                            store.removeTag(tag, from: card)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button {
                showTagAdd = true
            } label: {
                Label("添加标签", systemImage: "plus")
            }
        }
    }

    private func notesSection(for card: BusinessCard) -> some View {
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

    private func exportSection(for card: BusinessCard) -> some View {
        Section {
            ShareLink(item: ContactExporter.vCard(from: card)) {
                Label("导出为联系人 (vCard)", systemImage: "square.and.arrow.up")
            }
        }
    }

    private func metaSection(for card: BusinessCard) -> some View {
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

    /// 统一处理空字段与可点击跳转：有值时显示，`url` 非空则用 Link 包裹（拨号/邮件/网站）。
    @ViewBuilder
    private func fieldRow(title: String, value: String?, url: URL? = nil) -> some View {
        let display = (value?.isEmpty == false ? value! : nil)
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            Group {
                if let display {
                    if let url {
                        Link(destination: url) { Text(display) }
                    } else {
                        Text(display)
                            .textSelection(.enabled)
                    }
                } else {
                    Text("未填写")
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - URL 构造

    private static func telURL(_ number: String?) -> URL? {
        guard let number, !number.isEmpty else { return nil }
        let digits = number.filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }

    private static func mailURL(_ email: String?) -> URL? {
        guard let email, !email.isEmpty else { return nil }
        return URL(string: "mailto:\(email)")
    }

    private static func webURL(_ website: String?) -> URL? {
        guard let website, !website.isEmpty else { return nil }
        let trimmed = website.trimmingCharacters(in: .whitespaces)
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            return URL(string: trimmed)
        }
        return URL(string: "https://\(trimmed)")
    }
}

#Preview {
    NavigationStack {
        CardDetailView(card: PreviewSamples.cards[0], store: CardStore())
    }
}