import Foundation

/// 联系人导出：将 `BusinessCard` 转为 vCard 3.0 文本。
///
/// 纯函数、无副作用，便于单元测试。仅输出名片上实际存在的字段（空字段不生成对应行），
/// 不把 nil 补全为占位内容。不实现 CRM 云同步。
enum ContactExporter {

    /// 生成 vCard 3.0 字符串。姓名缺失时 `FN` 使用空串（vCard 规范要求 FN 行存在）。
    static func vCard(from card: BusinessCard) -> String {
        var lines: [String] = []
        lines.append("BEGIN:VCARD")
        lines.append("VERSION:3.0")

        let fullName = card.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        lines.append("FN:\(fullName)")
        lines.append("N:\(fullName)")

        if let company = nonEmpty(card.company) {
            lines.append("ORG:\(company)")
        }
        if let jobTitle = nonEmpty(card.jobTitle) {
            lines.append("TITLE:\(jobTitle)")
        }
        if let mobile = nonEmpty(card.mobile) {
            lines.append("TEL;TYPE=CELL:\(mobile)")
        }
        if let phone = nonEmpty(card.phone) {
            lines.append("TEL;TYPE=WORK:\(phone)")
        }
        if let email = nonEmpty(card.email) {
            lines.append("EMAIL:\(email)")
        }
        if let website = nonEmpty(card.website) {
            lines.append("URL:\(website)")
        }
        if let address = nonEmpty(card.address) {
            // ADR 用分号分段；整段地址放入 street 段，省略其余。
            lines.append("ADR;TYPE=WORK:;;\(escaped(address));;;;")
        }

        lines.append("END:VCARD")
        return lines.joined(separator: "\r\n")
    }

    /// 去掉首尾空白后，空串返回 `nil`。
    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// vCard 中需转义的字符：`\`、`;`、`,`、换行。
    private static func escaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}