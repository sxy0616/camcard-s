import SwiftUI

/// 根视图：承载名片夹的导航容器与共享数据状态。
struct ContentView: View {
    @State private var store = CardStore.defaultPersistentStore()

    var body: some View {
        CardListView(store: store)
    }
}

#Preview("空名片夹") {
    ContentView()
}

#Preview("含模拟数据") {
    let store = CardStore()
    store.loadSampleData()
    return CardListView(store: store)
}
