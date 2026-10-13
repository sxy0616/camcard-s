import Foundation
import Observation

/// 名片数据管理层：本阶段为内存态，承担列表/搜索/增删改的统一入口。
///
/// - 设计目的：让首页与详情页只与 `CardStore` 对话，不直接持有数组，便于后续替换为持久化实现（CoreData / 文件存储）。
/// - 本阶段仅实现当前实际用到的操作（all / search / add / update / delete），保留接口扩展空间但不预生成无用代码。
/// - 模拟数据加载由 Preview 或测试显式调用 `loadSampleData()`，与真实空状态严格隔离。
@Observable
final class CardStore {

    /// 当前持有的全部名片。新增/更新/删除均修改此数组，并通过 `@Observable` 自动驱动 UI 刷新。
    private(set) var cards: [BusinessCard] = []

    init() {
        // 真实启动时名片夹应为空；本初始化器故意不预填任何数据。
    }

    // MARK: - 读取

    /// 返回全部名片，按创建时间倒序（最新在前）。
    var allCards: [BusinessCard] {
        cards.sorted { $0.createdAt > $1.createdAt }
    }

    /// 按关键词搜索。匹配字段：姓名、公司、职位、手机、办公电话、Email。
    /// 大小写不敏感，自动忽略首尾空格；关键词为空时返回全部。
    func search(keyword: String) -> [BusinessCard] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return allCards }

        let lowercased = trimmed.lowercased()
        return allCards.filter { card in
            let candidates: [String?] = [
                card.name, card.company, card.jobTitle,
                card.mobile, card.phone, card.email
            ]
            return candidates.contains { field in
                field?.lowercased().contains(lowercased) ?? false
            }
        }
    }

    // MARK: - 写入

    /// 新增一张名片。返回新增后的对象（含 id / createdAt）。
    @discardableResult
    func add(_ card: BusinessCard) -> BusinessCard {
        cards.append(card)
        return card
    }

    /// 更新指定 id 的名片。若不存在则忽略。
    func update(_ card: BusinessCard) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[index] = card
    }

    /// 删除指定名片。若不存在则忽略。
    func delete(_ card: BusinessCard) {
        cards.removeAll { $0.id == card.id }
    }

    /// 按 IndexSet 删除，便于 SwiftUI 列表的 `.onDelete`。
    func delete(at offsets: IndexSet, in filtered: [BusinessCard]) {
        let idsToDelete = offsets.map { filtered[$0].id }
        cards.removeAll { idsToDelete.contains($0.id) }
    }

    // MARK: - 预览/测试辅助

    /// 仅用于 SwiftUI Preview 与单元测试，显式注入虚构名片。
    /// 真实 App 启动时不会调用此方法。
    func loadSampleData() {
        cards.append(contentsOf: PreviewSamples.cards)
    }
}
