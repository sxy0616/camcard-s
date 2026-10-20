import SwiftUI

/// 名片夹首页：列表展示、搜索、标签筛选、空状态、扫描入口。
struct CardListView: View {

    @Bindable var store: CardStore

    @State private var searchText: String = ""
    @State private var isSearching = false
    @State private var showScan = false
    @State private var selectedTag: String?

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
                ScanFlowView { image, rawText, fields in
                    let path = CardImageStore.save(image)
                    store.add(
                        BusinessCard(
                            imagePath: path,
                            rawText: rawText.isEmpty ? nil : rawText,
                            fields: fields
                        )
                    )
                }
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

    // MARK: - 标签筛选栏

    @ViewBuilder
    private var tagFilterBar: some View {
        if !store.allTags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tagChip("全部", selected: selectedTag == nil) { selectedTag = nil }
                    ForEach(store.allTags, id: \.self) { tag in
                        tagChip(tag, selected: selectedTag == tag) { selectedTag = tag }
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