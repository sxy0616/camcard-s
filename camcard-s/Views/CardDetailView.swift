import SwiftUI
import UIKit

/// 名片详情页：仿名片全能王布局——名片大图、姓名信息、四宫格操作条、分组字段与联系人导出。
///
/// 数据从 `CardStore` 实时查询（以 `card.id` 为准），确保编辑后详情页能立即刷新。
struct CardDetailView: View {
    let card: BusinessCard
    let store: CardStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var showEdit = false
    @State private var showDeleteConfirmation = false
    @State private var showTagAdd = false
    @State private var newTagName = ""
    @State private var showZoom = false
    @State private var vCardURL: URL?
    @State private var isSavingContact = false
    @State private var contactAlert: ContactAlert?
    @State private var operationError: String?

    /// 通讯录写入结果提示。
    private struct ContactAlert: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let offersSettings: Bool
    }

    var body: some View {
        Group {
            if let current = currentCard {
                detailContent(for: current)
            } else {
                ContentUnavailableView("名片已删除", systemImage: "person.crop.square.badge.xmark")
            }
        }
        .background(BrandTheme.background)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("编辑") {
                    showEdit = true
                }
                .fontWeight(.semibold)
                .accessibilityLabel("编辑名片")
                Menu {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("删除名片", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
        .navigationDestination(isPresented: $showEdit) {
            if let current = currentCard {
                CardEditView(card: current, store: store)
            }
        }
        .confirmationDialog("确定删除这张名片吗？", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("删除名片", role: .destructive) { deleteCurrentCard() }
            Button("取消", role: .cancel) {}
        }
        .alert("添加标签", isPresented: $showTagAdd) {
            TextField("标签名", text: $newTagName)
            Button("添加") {
                addTag(newTagName)
                newTagName = ""
            }
            Button("取消", role: .cancel) { newTagName = "" }
        }
        .alert(
            "操作失败",
            isPresented: Binding(
                get: { operationError != nil },
                set: { if !$0 { operationError = nil } }
            )
        ) {
            Button("好", role: .cancel) { operationError = nil }
        } message: {
            Text(operationError ?? "")
        }
        .fullScreenCover(isPresented: $showZoom) {
            NavigationStack {
                Group {
                    if let image = zoomImage {
                        ZoomableImageView(image: image)
                    }
                }
                .background(Color.black)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { showZoom = false }
                            .foregroundStyle(.white)
                    }
                }
                .toolbarBackground(.black, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
            }
        }
        .task(id: currentCard) {
            guard let current = currentCard else { return }
            vCardURL = try? ContactExporter.temporaryFileURL(for: current)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let current = currentCard {
                bottomActions(for: current)
            }
        }
        .alert(
            contactAlert?.title ?? "",
            isPresented: Binding(
                get: { contactAlert != nil },
                set: { if !$0 { contactAlert = nil } }
            ),
            presenting: contactAlert
        ) { alert in
            if alert.offersSettings {
                Button("前往设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button("取消", role: .cancel) {}
            } else {
                Button("好", role: .cancel) {}
            }
        } message: { alert in
            Text(alert.message)
        }
    }

    // MARK: - 数据

    private var currentCard: BusinessCard? {
        store.cards.first { $0.id == card.id }
    }

    private var displayImage: UIImage? {
        guard let current = currentCard else { return nil }
        return CardImageStore.load(from: current.processedImagePath ?? current.originalImagePath)
    }

    private var zoomImage: UIImage? { displayImage }

    // MARK: - 主体

    private func detailContent(for card: BusinessCard) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                if card.recognitionStatus == .pending {
                    pendingBanner
                }

                if let image = displayImage {
                    Button {
                        showZoom = true
                    } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 210)
                            .frame(maxWidth: .infinity)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
                            .shadow(color: .black.opacity(0.10), radius: 14, y: 7)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }

                nameBlock(for: card)
                quickActions(for: card)
                contactCard(for: card)
                tagsCard(for: card)
                if let notes = card.notes, !notes.isEmpty {
                    notesCard(notes)
                }
                metaSection(for: card)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
    }

    private var pendingBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(BrandTheme.pending)
            VStack(alignment: .leading, spacing: 2) {
                Text("这张名片尚未补全")
                    .font(.subheadline.weight(.semibold))
                Text("识别结果为空，点击「编辑」补录联系人信息。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(BrandTheme.pending.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func nameBlock(for card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(card.name?.isEmpty == false ? card.name! : "未填写姓名")
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(card.name?.isEmpty == false ? .primary : .secondary)

            let subtitle = [card.company, card.jobTitle]
                .compactMap { value -> String? in
                    guard let value, !value.isEmpty else { return nil }
                    return value
                }
                .joined(separator: " · ")

            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    // MARK: - 快捷操作

    private func quickActions(for card: BusinessCard) -> some View {
        HStack(spacing: 0) {
            quickAction(title: "电话", systemImage: "phone.fill", url: Self.telURL(card.primaryPhone))
            quickAction(title: "短信", systemImage: "message.fill", url: Self.smsURL(card.primaryPhone))
            quickAction(title: "邮件", systemImage: "envelope.fill", url: Self.mailURL(card.email))
            shareAction
        }
        .padding(.vertical, 14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private func quickAction(title: String, systemImage: String, url: URL?) -> some View {
        if let url {
            Link(destination: url) {
                quickActionLabel(title: title, systemImage: systemImage, enabled: true)
            }
            .frame(maxWidth: .infinity)
        } else {
            quickActionLabel(title: title, systemImage: systemImage, enabled: false)
                .frame(maxWidth: .infinity)
        }
    }

    private func quickActionLabel(title: String, systemImage: String, enabled: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 18))
                .foregroundStyle(enabled ? BrandTheme.blue : Color.secondary.opacity(0.4))
                .frame(width: 42, height: 42)
                .background((enabled ? BrandTheme.blue : Color.secondary).opacity(0.1))
                .clipShape(Circle())
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(enabled ? .primary : .tertiary)
        }
    }

    @ViewBuilder
    private var shareAction: some View {
        if let vCardURL {
            ShareLink(item: vCardURL) {
                quickActionLabel(title: "分享", systemImage: "square.and.arrow.up", enabled: true)
            }
            .frame(maxWidth: .infinity)
        } else {
            quickActionLabel(title: "分享", systemImage: "square.and.arrow.up", enabled: false)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 分组卡片

    private func contactCard(for card: BusinessCard) -> some View {
        VStack(spacing: 0) {
            ForEach(card.phones) { entry in
                infoRow(
                    title: entry.label.displayName,
                    value: entry.number,
                    systemImage: icon(for: entry.label),
                    url: entry.label == .fax ? nil : Self.telURL(entry.number)
                )
                Divider().padding(.leading, 38)
            }

            ForEach(card.emails, id: \.self) { email in
                infoRow(
                    title: "邮箱",
                    value: email,
                    systemImage: "envelope",
                    url: Self.mailURL(email)
                )
                Divider().padding(.leading, 38)
            }

            if let website = card.website, !website.isEmpty {
                infoRow(title: "网站", value: website, systemImage: "globe", url: Self.webURL(website))
                Divider().padding(.leading, 38)
            }

            if let address = card.address, !address.isEmpty {
                infoRow(title: "地址", value: address, systemImage: "mappin.and.ellipse", url: nil)
            }
        }
        .brandCard(padding: 14)
    }

    // MARK: - 底部操作

    /// 底部双按钮：存入通讯录 / 交换名片（分享 .vcf）。
    private func bottomActions(for card: BusinessCard) -> some View {
        HStack(spacing: 12) {
            Button {
                saveToContacts(card)
            } label: {
                HStack(spacing: 6) {
                    if isSavingContact {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "person.crop.circle.badge.plus")
                    }
                    Text(isSavingContact ? "正在写入…" : "存入通讯录")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(BrandTheme.blue)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isSavingContact)

            if let vCardURL {
                ShareLink(item: vCardURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                        Text("交换名片")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.blue)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(BrandTheme.blue.opacity(0.09))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityLabel("交换名片，分享 vCard 文件")
            } else {
                Text("交换名片")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.secondary.opacity(0.4))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider() }
    }

    private func tagsCard(for card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("标签", systemImage: "tag")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    showTagAdd = true
                } label: {
                    Image(systemName: "plus.circle")
                }
                .accessibilityLabel("添加标签")
            }

            if card.tags.isEmpty {
                Text("未添加标签")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(card.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 12))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(BrandTheme.blue.opacity(0.1))
                                .foregroundStyle(BrandTheme.blue)
                                .clipShape(Capsule())
                                .contextMenu {
                                    Button(role: .destructive) {
                                        removeTag(tag, from: card)
                                    } label: {
                                        Label("删除标签", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
            }
        }
        .brandCard(padding: 14)
    }

    private func notesCard(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("备注", systemImage: "note.text")
                .font(.subheadline.weight(.semibold))
            Text(notes)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        .brandCard(padding: 14)
    }

    private func metaSection(for card: BusinessCard) -> some View {
        Text("创建于 \(card.createdAt.formatted(date: .abbreviated, time: .shortened))")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
    }

    @ViewBuilder
    private func infoRow(title: String, value: String, systemImage: String, url: URL?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 14))
                .foregroundStyle(BrandTheme.blue)
                .frame(width: 26)

            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .leading)

            if let url {
                Link(destination: url) {
                    Text(value)
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(value)
                    .font(.subheadline)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 11)
    }

    private func icon(for label: PhoneLabel) -> String {
        switch label {
        case .mobile: return "iphone"
        case .work: return "phone"
        case .fax: return "printer"
        case .other: return "phone.circle"
        }
    }

    // MARK: - 操作

    private func addTag(_ tag: String) {
        guard let current = currentCard else { return }
        do {
            try store.addTag(tag, to: current)
        } catch {
            operationError = error.localizedDescription
        }
    }

    private func removeTag(_ tag: String, from card: BusinessCard) {
        do {
            try store.removeTag(tag, from: card)
        } catch {
            operationError = error.localizedDescription
        }
    }

    private func deleteCurrentCard() {
        guard let current = currentCard else { return }
        do {
            try store.delete(current)
            dismiss()
        } catch {
            operationError = error.localizedDescription
        }
    }

    private func saveToContacts(_ card: BusinessCard) {
        isSavingContact = true
        Task {
            let result = await ContactWriter.save(card)
            isSavingContact = false
            switch result {
            case .saved:
                contactAlert = ContactAlert(
                    title: "已保存到通讯录",
                    message: "可在系统「通讯录」中查看这条联系人。",
                    offersSettings: false
                )
            case .denied:
                contactAlert = ContactAlert(
                    title: "无法访问通讯录",
                    message: "请在系统设置中允许 CamCard 访问通讯录后重试。",
                    offersSettings: true
                )
            case .failed(let message):
                contactAlert = ContactAlert(
                    title: "保存失败",
                    message: message,
                    offersSettings: false
                )
            }
        }
    }

    // MARK: - URL 构造

    private static func telURL(_ number: String?) -> URL? {
        guard let number, !number.isEmpty else { return nil }
        let digits = number.filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }

    private static func smsURL(_ number: String?) -> URL? {
        guard let number, !number.isEmpty else { return nil }
        let digits = number.filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : URL(string: "sms:\(digits)")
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
