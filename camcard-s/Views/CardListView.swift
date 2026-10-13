import SwiftUI

/// 名片夹首页：列表展示、搜索、空状态、扫描入口。
struct CardListView: View {

    @Bindable var store: CardStore

    @State private var searchText: String = ""
    @State private var isSearching = false
    @State private var showScan = false

    var body: some View {
        NavigationStack {
            content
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
                .sheet(isPresented: $showScan) {
                    ScanPlaceholderView()
                        .presentationDetents([.medium])
                }
        }
    }

    /// 主体内容根据状态切换：空名片夹 / 无搜索结果 / 名片列表。
    @ViewBuilder
    private var content: some View {
        let visible = store.search(keyword: searchText)

        if store.cards.isEmpty {
            emptyCardFolder
        } else if visible.isEmpty {
            emptySearchResult
        } else {
            cardList(visible)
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

    /// 搜索无结果：与"空名片夹"刻意区分。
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
