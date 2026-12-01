import Foundation

/// 电话号码的类别。
///
/// - `mobile`：手机。
/// - `work`：办公电话。
/// - `fax`：传真。
/// - `other`：名片上未注明类型，或用户尚未分类。用于避免“按出现顺序猜类型”。
enum PhoneLabel: String, Codable, CaseIterable, Hashable, Sendable {
    case mobile
    case work
    case fax
    case other

    /// 界面上显示的中文名称。
    var displayName: String {
        switch self {
        case .mobile: return "手机"
        case .work: return "办公电话"
        case .fax: return "传真"
        case .other: return "电话"
        }
    }
}

/// 一条带类型的电话号码。
///
/// 一张名片可以有多个手机、办公电话或传真；`id` 仅用于界面上增删排序，不参与业务语义。
struct PhoneEntry: Identifiable, Hashable, Codable, Sendable {
    var id: UUID
    var label: PhoneLabel
    var number: String

    init(id: UUID = UUID(), label: PhoneLabel, number: String) {
        self.id = id
        self.label = label
        self.number = number
    }

    /// `id` 只服务于界面增删排序，不参与业务比较，避免同号码因随机 id 而不相等。
    static func == (lhs: PhoneEntry, rhs: PhoneEntry) -> Bool {
        lhs.label == rhs.label && lhs.number == rhs.number
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(label)
        hasher.combine(number)
    }
}
