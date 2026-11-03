import SwiftUI

/// 名片夹首页：列表展示、搜索、标签筛选、空状态、扫描入口。
struct CardListView: View {

    @Bindable var store: CardStore

    @State private var searchText: String = ""
    @State private var isSearching = false
    @State private var showScan = false
    @State private var selectedTag: String?
    /// 用于“开始新名片库”前的二次确认。
    @State private var showStartFreshConfirmation = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tagFilterBar
                content
            }
            .navigationTitle("名片夹")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "搜索姓名、公司、电话、邮箱")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showScan = true
                    } label: {
                        Label("扫描名片", systemImage: "plus.circle")
                    }
                    .accessibilityLabel("扫描名片")
                }
            }
            .fullScreenCover(isPresented: $showScan) {
                ScanFlowView { image, processedImage, rawText, fields in
                    let originalPath = CardImageStore.save(image)
                    let processedPath = processedImage.flatMap { CardImageStore.save($0) }
                    store.add(
                        BusinessCard(
                            imagePath: originalPath,
                            processedImagePath: processedPath,
                            rawText: rawText.isEmpty ? nil : rawText,
                            fields: fields
                        )
                    )
                }
            }
            .alert(
                "数据读取失败",
                isPresented: readErrorAlertBinding
            ) {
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
    }

    /// 当前可见的名片：先按关键词搜索，再按标签过滤。
    private var visibleCards: [BusinessCard] {
        var result = store.search(keyword: searchText)
        if let selectedTag {
            result = result.filter { $0.tags.contains(selectedTag) }
        }
        return result
    }

    // MARK: - 数据读取失败告警

    /// 告警显隐由 store 的恢复状态驱动；“暂不处理”只关闭弹窗、不解除写保护。
    private var readErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.dataFileStatus.hasUnresolvedReadFailure && !store.dataWarningDismissed },
            set: { if !$0 { store.dismissDataReadWarning() } }
        )
    }

    /// 依据备份是否成功区分提示文案；不向用户暴露系统内部错误细节。
    private var readErrorAlertMessage: String {
        if store.dataFileStatus == .backupFailed {
            return "原有名片数据无法读取，备份也未成功。为避免丢失唯一的数据文件，当前已禁止写入。"
        }
        return "原有名片数据无法读取，已成功备份原始文件。应用无法自动恢复这些名片。你可以暂不处理，或在保留备份的前提下开始一个新的名片库。"
    }

    // MARK: - 标签筛选栏

    @ViewBuilder
    private var tagFilterBar: some View {
        if !store.allTags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tagChip("全部", selected: selectedTag == nil) { selectedTag = nil }
                    ForEach(store.allTags, id: \.self) { tag in
                        tagChip(tag, selected: selectedTag == tag) { selectedTag = tag }
                            // 长按标签可全局删除（对应要求“删除标签”）。
                            .contextMenu {
                                Button(role: .destructive) {
                                    store.removeTagGlobally(tag)
                                    if selectedTag == tag { selectedTag = nil }
                                } label: {
                                    Label("删除标签“\(tag)”", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
        }
    }

    private func tagChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.secondary.opacity(0.12)))
                .foregroundStyle(selected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 主体

    /// 主体内容根据状态切换：空名片夹 / 无搜索结果 / 名片列表。
    @ViewBuilder
    private var content: some View {
        if store.cards.isEmpty {
            emptyCardFolder
        } else if visibleCards.isEmpty {
            emptySearchResult
        } else {
            cardList(visibleCards)
        }
    }

    /// 首次启动空状态：尚无任何名片。提供扫描入口。
    private var emptyCardFolder: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.square")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("名片夹是空的")
                    .font(.headline)
                Text("扫描或导入第一张名片开始管理")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                showScan = true
            } label: {
                Label("扫描名片", systemImage: "viewfinder")
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .multilineTextAlignment(.center)
        .padding()
    }

    /// 搜索/筛选无结果：与"空名片夹"刻意区分。
    private var emptySearchResult: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(.secondary)

            Text("没有找到匹配的名片")
                .font(.headline)

            Text("尝试调整关键词或检查拼写")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .multilineTextAlignment(.center)
        .padding()
    }

    /// 名片列表。
    private func cardList(_ cards: [BusinessCard]) -> some View {
        List {
            ForEach(cards) { card in
                NavigationLink(value: card) {
                    CardRowView(card: card)
                }
            }
            .onDelete { offsets in
                store.delete(at: offsets, in: cards)
            }
        }
        .listStyle(.plain)
        .navigationDestination(for: BusinessCard.self) { card in
            CardDetailView(card: card, store: store)
        }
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