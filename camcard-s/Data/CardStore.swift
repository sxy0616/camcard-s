import Foundation
import Observation

/// 名片数据管理层：承担列表/搜索/增删改/标签的统一入口。
///
/// - 支持本地持久化：注入 `storageURL` 后，写操作会落盘（JSON），启动时自动加载；不注入则纯内存（预览/测试用）。
/// - 让首页与详情页只与 `CardStore` 对话，不直接持有数组。
/// - 模拟数据加载由 Preview 或测试显式调用 `loadSampleData()`，与真实空状态严格隔离。
@Observable
final class CardStore {

    /// 持久化数据文件的加载与恢复状态。
    enum DataFileStatus: Equatable {
        /// 正常：文件缺失（首次启动）或已成功加载。
        case ready
        /// 解码失败，且原文件已成功备份。处于写保护，等待用户决定忽略或开启新库。
        case backupSucceeded
        /// 解码失败，且备份也失败。处于写保护，需用户重试备份。
        case backupFailed
        /// 用户已明确授权（此前已成功备份），开始一个全新的空名片库（解除写保护）。
        case freshLibrary

        /// 是否禁止写入磁盘（写保护）。
        var isWriteProtected: Bool {
            switch self {
            case .ready, .freshLibrary: return false
            case .backupSucceeded, .backupFailed: return true
            }
        }

        /// 是否仍存在未解决的“读取失败”（用于决定是否展示警告弹窗）。
        var hasUnresolvedReadFailure: Bool {
            switch self {
            case .backupSucceeded, .backupFailed: return true
            case .ready, .freshLibrary: return false
            }
        }
    }

    /// 当前持有的全部名片。新增/更新/删除均修改此数组，并通过 `@Observable` 自动驱动 UI 刷新。
    private(set) var cards: [BusinessCard] = []

    /// 持久化文件位置；`nil` 表示不落盘（纯内存）。
    private let storageURL: URL?

    /// 数据文件的加载/恢复状态。默认 `.ready`。
    private(set) var dataFileStatus: DataFileStatus = .ready

    /// 用户是否已暂时关闭读取失败警告（仅影响弹窗显隐，不影响写保护）。
    private(set) var dataWarningDismissed = false

    /// 备份实现（可注入，便于测试模拟备份失败）。默认使用真实文件系统复制。
    private let backupHandler: (URL) -> Bool

    /// - Parameter storageURL: 持久化文件位置。传 `nil` 时为纯内存（默认，供测试/预览）。
    /// - Parameter backupHandler: 备份实现注入点，便于测试模拟备份失败；默认使用真实文件复制。
    init(storageURL: URL? = nil, backupHandler: ((URL) -> Bool)? = nil) {
        self.storageURL = storageURL
        self.backupHandler = backupHandler ?? { CardStore.defaultBackup(at: $0) }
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

    /// 删除指定名片。若不存在则忽略（不触发持久化）。
    func delete(_ card: BusinessCard) {
        let countBefore = cards.count
        cards.removeAll { $0.id == card.id }
        if cards.count != countBefore {
            persist()
        }
    }

    /// 按 IndexSet 删除，便于 SwiftUI 列表的 `.onDelete`。无实际删除不触发持久化。
    func delete(at offsets: IndexSet, in filtered: [BusinessCard]) {
        let idsToDelete = offsets.map { filtered[$0].id }
        let countBefore = cards.count
        cards.removeAll { idsToDelete.contains($0.id) }
        if cards.count != countBefore {
            persist()
        }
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

    /// 从所有名片移除该标签（全局删除标签）。无实际变化不触发持久化。
    func removeTagGlobally(_ tag: String) {
        var changed = false
        for index in cards.indices {
            let countBefore = cards[index].tags.count
            cards[index].tags.removeAll { $0 == tag }
            if cards[index].tags.count != countBefore {
                changed = true
            }
        }
        if changed {
            persist()
        }
    }

    /// 返回含有指定标签的名片。
    func cards(withTag tag: String) -> [BusinessCard] {
        allCards.filter { $0.tags.contains(tag) }
    }

    // MARK: - 持久化 / 数据恢复

    /// 暂时关闭数据读取失败警告；不改动写保护状态。
    /// 此后仍不会写入磁盘，直到成功备份并明确开启新库。
    func dismissDataReadWarning() {
        dataWarningDismissed = true
    }

    /// 重新尝试备份损坏的原文件。仅在备份失败的写保护状态下有意义。
    @discardableResult
    func retryBackup() -> Bool {
        guard let storageURL, dataFileStatus == .backupFailed else { return false }
        let ok = backupHandler(storageURL)
        if ok {
            dataFileStatus = .backupSucceeded
        }
        return ok
    }

    /// 明确授权开始一个全新的空名片库。
    /// 前提：原文件必须已成功备份。备份失败时本操作无效（防止覆盖唯一副本）。
    func startFreshLibraryAfterBackup() {
        guard dataFileStatus == .backupSucceeded else { return }
        cards = []
        dataWarningDismissed = false
        dataFileStatus = .freshLibrary
    }

    private func load(from url: URL) {
        // 文件不存在 = 首次启动，正常初始化为空名片夹。
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let data = try Data(contentsOf: url)
            cards = try JSONDecoder().decode([BusinessCard].self, from: data)
        } catch {
            // 文件存在但解码失败：进入写保护。
            // 不得把“读取失败”当作“没有名片”继续使用并覆盖原文件；
            // 原文件保持原样，并尝试备份。
            cards = []
            dataWarningDismissed = false
            let backedUp = backupHandler(url)
            dataFileStatus = backedUp ? .backupSucceeded : .backupFailed
        }
    }

    /// 默认备份实现：把原文件复制为 `cards.corrupted-<UUID>.json`，
    /// 并校验备份内容与原文件一致；任何一步失败都返回 `false`。
    private static func defaultBackup(at url: URL) -> Bool {
        do {
            let directory = url.deletingLastPathComponent()
            let backupURL = directory.appendingPathComponent(
                "cards.corrupted-\(UUID().uuidString).json"
            )
            try FileManager.default.copyItem(at: url, to: backupURL)
            let original = try Data(contentsOf: url)
            let copy = try Data(contentsOf: backupURL)
            guard original == copy else {
                try? FileManager.default.removeItem(at: backupURL)
                return false
            }
            return true
        } catch {
            return false
        }
    }

    private func persist() {
        guard let storageURL, !dataFileStatus.isWriteProtected else { return }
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