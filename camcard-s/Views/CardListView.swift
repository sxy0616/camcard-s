import SwiftUI
import UIKit

/// 名片图片写入失败。
enum CardSaveError: LocalizedError {
    case imageWriteFailed

    var errorDescription: String? {
        "名片图片保存失败，请检查设备存储空间后重试。"
    }
}

/// 名片夹首页：仿名片全能王布局——蓝色渐变头部（搜索胶囊 + 快捷入口）、
/// 白色悬浮大圆角列表、按日期分组、行内“…”菜单与“管理”批量删除。
struct CardListView: View {

    @Bindable var store: CardStore

    @State private var path: [BusinessCard] = []
    @State private var searchText: String = ""
    @State private var selectedTag: String?
    @State private var showScan = false
    @State private var scanSource: ScanInitialSource?
    @State private var showManualEntry = false
    /// 保存成功后待推送详情的名片；等全屏/弹层完全关闭后再 push，避免转场竞争。
    @State private var pendingSavedCard: BusinessCard?
    @State private var operationError: String?
    /// 用于“开始新名片库”前的二次确认。
    @State private var showStartFreshConfirmation = false
    /// 列表管理模式：行尾显示删除按钮。
    @State private var isManaging = false
    @State private var showTagManager = false

    var body: some View {
        GeometryReader { proxy in
            NavigationStack(path: $path) {
                ZStack(alignment: .top) {
                    BrandTheme.headerGradient
                        .ignoresSafeArea()

                    VStack(spacing: 0) {
                        header
                        sheet
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: BusinessCard.self) { card in
                    CardDetailView(card: card, store: store)
                }
                .fullScreenCover(
                    isPresented: $showScan,
                    onDismiss: {
                        scanSource = nil
                        pushPendingCardIfNeeded()
                    }
                ) {
                    ScanFlowView(
                        startWith: scanSource,
                        cardCount: store.cards.count,
                        onSave: { image, processedImage, rawText, fields in
                            try saveCard(
                                image: image,
                                processedImage: processedImage,
                                rawText: rawText,
                                fields: fields
                            )
                        },
                        onSaved: { card in
                            pendingSavedCard = card
                            showScan = false
                        }
                    )
                }
                .sheet(isPresented: $showManualEntry, onDismiss: pushPendingCardIfNeeded) {
                    NavigationStack {
                        CardCorrectionView(image: nil, rawText: "") { fields in
                            let card = try store.add(
                                BusinessCard(imagePath: nil, rawText: nil, fields: fields)
                            )
                            pendingSavedCard = card
                            showManualEntry = false
                        }
                    }
                }
                .sheet(isPresented: $showTagManager) {
                    TagManagerSheet(store: store)
                }
                .alert("操作失败", isPresented: operationErrorBinding) {
                    Button("好", role: .cancel) { operationError = nil }
                } message: {
                    Text(operationError ?? "")
                }
                .alert("数据读取失败", isPresented: readErrorAlertBinding) {
                    if store.dataFileStatus == .backupFailed {
                        Button("重新尝试备份") { _ = store.retryBackup() }
                        Button("暂不处理", role: .cancel) { store.dismissDataReadWarning() }
                    } else {
                        Button("备份后开始新名片库", role: .destructive) { showStartFreshConfirmation = true }
                        Button("暂不处理", role: .cancel) { store.dismissDataReadWarning() }
                    }
                } message: {
                    Text(readErrorAlertMessage)
                }
                .confirmationDialog(
                    "开始新的名片库？",
                    isPresented: $showStartFreshConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("开始新名片库，保留备份", role: .destructive) {
                        store.startFreshLibraryAfterBackup()
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("旧数据文件已备份。开始新库后当前列表将被清空，之后新增名片才会写入磁盘。")
                }
            }
            .tint(BrandTheme.blue)
            .overlay(alignment: .top) {
                if path.isEmpty {
                    BrandTheme.headerTop
                        .frame(height: proxy.safeAreaInsets.top)
                        .offset(y: -proxy.safeAreaInsets.top)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    // MARK: - 蓝色渐变头部

    private var header: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                searchPill
                addMenu
            }

            HStack(spacing: 0) {
                quickEntry(title: "拍摄名片", systemImage: "camera") {
                    startScan(.camera)
                }
                quickEntry(title: "相册导入", systemImage: "photo.on.rectangle") {
                    startScan(.library)
                }
                quickEntry(title: "手动录入", systemImage: "square.and.pencil") {
                    showManualEntry = true
                }
                quickEntry(title: "标签管理", systemImage: "tag") {
                    showTagManager = true
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 22)
    }

    private var searchPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("姓名、公司、职位搜索", text: $searchText)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .background(Color.white)
        .clipShape(Capsule())
    }

    private var addMenu: some View {
        Menu {
            Button {
                startScan(.camera)
            } label: {
                Label("拍摄名片", systemImage: "camera")
            }
            Button {
                startScan(.library)
            } label: {
                Label("从相册导入", systemImage: "photo.on.rectangle")
            }
            Button {
                showManualEntry = true
            } label: {
                Label("手动输入", systemImage: "square.and.pencil")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 30, height: 38)
        }
        .accessibilityLabel("添加名片")
    }

    private func quickEntry(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .regular))
                Text(title)
                    .font(.system(size: 11))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 白色悬浮列表

    private var sheet: some View {
        VStack(spacing: 0) {
            sheetHeader
            tagFilterBar
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: BrandTheme.sheetRadius,
                topTrailingRadius: BrandTheme.sheetRadius,
                style: .continuous
            )
        )
        .ignoresSafeArea(edges: .bottom)
    }

    private var sheetHeader: some View {
        HStack(alignment: .center) {
            HStack(spacing: 2) {
                Text("我的名片")
                    .font(.system(size: 20, weight: .bold))
                Text("（\(store.cards.count)张）")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isManaging.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: isManaging ? "checkmark" : "slider.horizontal.3")
                        .font(.system(size: 11, weight: .semibold))
                    Text(isManaging ? "完成" : "管理")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.10), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    // MARK: - 标签筛选

    @ViewBuilder
    private var tagFilterBar: some View {
        if !store.allTags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tagChip("全部", selected: selectedTag == nil) { selectedTag = nil }
                    ForEach(store.allTags, id: \.self) { tag in
                        tagChip(tag, selected: selectedTag == tag) { selectedTag = tag }
                            .contextMenu {
                                Button(role: .destructive) {
                                    do {
                                        try store.removeTagGlobally(tag)
                                        if selectedTag == tag { selectedTag = nil }
                                    } catch {
                                        operationError = error.localizedDescription
                                    }
                                } label: {
                                    Label("删除标签“\(tag)”", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
        }
    }

    private func tagChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? BrandTheme.blue : BrandTheme.background)
                .foregroundStyle(selected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 主体

    private var visibleCards: [BusinessCard] {
        var result = store.search(keyword: searchText)
        if let selectedTag {
            result = result.filter { $0.tags.contains(selectedTag) }
        }
        return result
    }

    @ViewBuilder
    private var content: some View {
        if store.cards.isEmpty {
            emptyCardFolder
        } else if visibleCards.isEmpty {
            emptySearchResult
        } else {
            cardList
        }
    }

    private var emptyCardFolder: some View {
        VStack(spacing: 16) {
            Spacer()

            ZStack {
                Circle()
                    .fill(BrandTheme.blue.opacity(0.08))
                    .frame(width: 104, height: 104)
                Image(systemName: "person.text.rectangle")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(BrandTheme.blue)
            }

            VStack(spacing: 6) {
                Text("还没有名片")
                    .font(.headline)
                Text("拍摄或导入第一张名片，开始管理你的联系人")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                Button {
                    startScan(.camera)
                } label: {
                    Label("拍摄名片", systemImage: "camera.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandTheme.blue)
                .controlSize(.large)

                Button {
                    startScan(.library)
                } label: {
                    Label("从相册导入", systemImage: "photo.on.rectangle")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.horizontal, 40)
            .padding(.top, 4)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var emptySearchResult: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.tertiary)
            Text("没有找到匹配的名片")
                .font(.headline)
            Text("尝试调整关键词或检查拼写")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding()
    }

    private var cardList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(groupedVisibleCards) { group in
                    Text(group.title)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 4)

                    ForEach(group.cards) { card in
                        CardRowView(
                            card: card,
                            isManaging: isManaging,
                            onOpen: { path.append(card) },
                            onDelete: { delete(card) }
                        )
                        Divider()
                            .padding(.leading, 72)
                            .padding(.trailing, 16)
                    }
                }
            }
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - 日期分组

    private struct CardDayGroup: Identifiable {
        let id: Date
        let title: String
        let cards: [BusinessCard]
    }

    private var groupedVisibleCards: [CardDayGroup] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: visibleCards) { calendar.startOfDay(for: $0.createdAt) }
        return groups.keys.sorted(by: >).map { day in
            CardDayGroup(
                id: day,
                title: Self.dayTitle(for: day, calendar: calendar),
                cards: (groups[day] ?? []).sorted { $0.createdAt > $1.createdAt }
            )
        }
    }

    private static func dayTitle(for day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "今天" }
        if calendar.isDateInYesterday(day) { return "昨天" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        if calendar.component(.year, from: day) == calendar.component(.year, from: Date()) {
            formatter.dateFormat = "M月d日"
        } else {
            formatter.dateFormat = "yyyy年M月d日"
        }
        return formatter.string(from: day)
    }

    // MARK: - 保存与导航

    private func startScan(_ source: ScanInitialSource) {
        scanSource = source
        showScan = true
    }

    private func pushPendingCardIfNeeded() {
        guard let card = pendingSavedCard else { return }
        pendingSavedCard = nil
        path.append(card)
    }

    private func delete(_ card: BusinessCard) {
        do {
            try store.delete(card)
        } catch {
            operationError = error.localizedDescription
        }
    }

    /// 图片落盘失败或数据层写入失败时抛出，由校正页提示用户，避免“保存成功”的假象。
    private func saveCard(
        image: UIImage,
        processedImage: UIImage?,
        rawText: String,
        fields: ContactFields
    ) throws -> BusinessCard {
        guard let originalPath = CardImageStore.save(image) else {
            throw CardSaveError.imageWriteFailed
        }

        var processedPath: String?
        if let processedImage {
            guard let savedPath = CardImageStore.save(processedImage) else {
                throw CardSaveError.imageWriteFailed
            }
            processedPath = savedPath
        }

        let card = BusinessCard(
            imagePath: originalPath,
            processedImagePath: processedPath,
            rawText: rawText.isEmpty ? nil : rawText,
            fields: fields
        )
        return try store.add(card)
    }

    // MARK: - 数据读取失败告警

    private var readErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.dataFileStatus.hasUnresolvedReadFailure && !store.dataWarningDismissed },
            set: { if !$0 { store.dismissDataReadWarning() } }
        )
    }

    private var readErrorAlertMessage: String {
        if store.dataFileStatus == .backupFailed {
            return "原有名片数据无法读取，备份也未成功。为避免丢失唯一的数据文件，当前已禁止写入。"
        }
        return "原有名片数据无法读取，已成功备份原始文件。应用无法自动恢复这些名片。你可以暂不处理，或在保留备份的前提下开始一个新的名片库。"
    }

    private var operationErrorBinding: Binding<Bool> {
        Binding(
            get: { operationError != nil },
            set: { if !$0 { operationError = nil } }
        )
    }
}

// MARK: - 标签管理

/// 标签管理弹层：查看全部标签及其名片数量，支持左滑删除。
private struct TagManagerSheet: View {
    let store: CardStore

    @Environment(\.dismiss) private var dismiss
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if store.allTags.isEmpty {
                    Text("还没有标签，可在名片详情页添加。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.allTags, id: \.self) { tag in
                        HStack {
                            Text(tag)
                            Spacer()
                            Text("\(store.cards(withTag: tag).count) 张")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        let tags = store.allTags
                        for offset in offsets {
                            do {
                                try store.removeTagGlobally(tags[offset])
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
                }
            }
            .navigationTitle("标签管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .alert(
                "操作失败",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("空名片夹") {
    CardListView(store: CardStore())
}

#Preview("含模拟数据") {
    let store = CardStore()
    store.loadSampleData()
    return CardListView(store: store)
}
