import Foundation
import Observation

/// 名片数据管理层：承担列表/搜索/增删改/标签的统一入口。
///
/// - 支持本地持久化：注入 `storageURL` 后，写操作会落盘（JSON），启动时自动加载；不注入则纯内存（预览/测试用）。
/// - 让首页与详情页只与 `CardStore` 对话，不直接持有数组。
/// - 模拟数据加载由 Preview 或测试显式调用 `loadSampleData()`，与真实空状态严格隔离。
@Observable
final class CardStore {

    /// 当前持有的全部名片。新增/更新/删除均修改此数组，并通过 `@Observable` 自动驱动 UI 刷新。
    private(set) var cards: [BusinessCard] = []

    /// 持久化文件位置；`nil` 表示不落盘（纯内存）。
    private let storageURL: URL?

    /// - Parameter storageURL: 持久化文件位置。传 `nil` 时为纯内存（默认，供测试/预览）。
    init(storageURL: URL? = nil) {
        self.storageURL = storageURL
        if let storageURL {
            load(from: storageURL)
        }
    }

    /// 创建使用默认持久化位置的 store（Application Support/CamCardReplica/cards.json）。
    static func defaultPersistentStore() -> CardStore {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return CardStore()
        }
        let directory = base.appendingPathComponent("CamCardReplica", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return CardStore(storageURL: directory.appendingPathComponent("cards.json"))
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
        persist()
        return card
    }

    /// 更新指定 id 的名片。若不存在则忽略。
    func update(_ card: BusinessCard) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[index] = card
        persist()
    }

    /// 删除指定名片。若不存在则忽略。
    func delete(_ card: BusinessCard) {
        cards.removeAll { $0.id == card.id }
        persist()
    }

    /// 按 IndexSet 删除，便于 SwiftUI 列表的 `.onDelete`。
    func delete(at offsets: IndexSet, in filtered: [BusinessCard]) {
        let idsToDelete = offsets.map { filtered[$0].id }
        cards.removeAll { idsToDelete.contains($0.id) }
        persist()
    }

    // MARK: - 标签

    /// 全部标签（去重、按字典序），作为标签筛选/管理的来源。
    var allTags: [String] {
        var set = Set<String>()
        for card in cards { set.formUnion(card.tags) }
        return set.sorted()
    }

    /// 给某张名片添加标签。重复添加或空标签被忽略。
    func addTag(_ tag: String, to card: BusinessCard) {
        let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var target = cards.first(where: { $0.id == card.id }) else { return }
        guard !target.tags.contains(trimmed) else { return }
        target.tags.append(trimmed)
        update(target)
    }

    /// 从某张名片移除单个标签。
    func removeTag(_ tag: String, from card: BusinessCard) {
        guard var target = cards.first(where: { $0.id == card.id }) else { return }
        target.tags.removeAll { $0 == tag }
        update(target)
    }

    /// 从所有名片移除该标签（全局删除标签）。
    func removeTagGlobally(_ tag: String) {
        for index in cards.indices {
            cards[index].tags.removeAll { $0 == tag }
        }
        persist()
    }

    /// 返回含有指定标签的名片。
    func cards(withTag tag: String) -> [BusinessCard] {
        allCards.filter { $0.tags.contains(tag) }
    }

    // MARK: - 持久化

    private func load(from url: URL) {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([BusinessCard].self, from: data) else {
            return
        }
        cards = decoded
    }

    private func persist() {
        guard let storageURL else { return }
        do {
            let data = try JSONEncoder().encode(cards)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            // 持久化失败不阻断内存操作；后续可扩展错误上报。
        }
    }

    // MARK: - 预览/测试辅助

    /// 仅用于 SwiftUI Preview 与单元测试，显式注入虚构名片。
    /// 真实 App 启动时不会调用此方法。
    func loadSampleData() {
        cards.append(contentsOf: PreviewSamples.cards)
        persist()
    }
}