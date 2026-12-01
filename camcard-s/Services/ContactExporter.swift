import Foundation

/// 联系人导出：将 `BusinessCard` 转为 vCard 3.0 文本。
///
/// 纯函数、无副作用，便于单元测试。仅输出名片上实际存在的字段（空字段不生成对应行），
/// 不把 nil 补全为占位内容。不实现 CRM 云同步。
///
/// 转义规则（RFC 2426 / vCard 3.0）：
/// - 所有文本值中的反斜杠、换行必须转义；
/// - 单值文本属性（`FN` / `TITLE` / `ADR` 组件等）中的 `,` 与 `;` 也必须转义；
/// - 结构化属性（`N` / `ORG`）的分号是**组件分隔符**：本项目把整个姓名放入 `N` 的姓氏组件、
///   整个公司放入 `ORG` 的组织名组件，因此字段内部出现的 `;` / `,` 一律转义，
///   保证不会产生额外的结构组件（结构分隔符只由本类型自己生成的分号承担）。
enum ContactExporter {

    /// 生成 vCard 3.0 字符串。姓名缺失时 `FN` 使用空串（vCard 规范要求 FN 行存在）。
    static func vCard(from card: BusinessCard) -> String {
        var lines: [String] = []
        lines.append("BEGIN:VCARD")
        lines.append("VERSION:3.0")

        let fullName = card.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        lines.append("FN:\(escapedText(fullName))")
        lines.append("N:\(escapedText(fullName))")

        if let company = nonEmpty(card.company) {
            lines.append("ORG:\(escapedText(company))")
        }
        if let jobTitle = nonEmpty(card.jobTitle) {
            lines.append("TITLE:\(escapedText(jobTitle))")
        }
        for phone in card.phones {
            let number = phone.number.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !number.isEmpty else { continue }
            switch phone.label {
            case .mobile:
                lines.append("TEL;TYPE=CELL:\(escapedText(number))")
            case .work:
                lines.append("TEL;TYPE=WORK:\(escapedText(number))")
            case .fax:
                lines.append("TEL;TYPE=FAX:\(escapedText(number))")
            case .other:
                lines.append("TEL:\(escapedText(number))")
            }
        }
        for email in card.emails {
            let value = email.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            lines.append("EMAIL:\(escapedText(value))")
        }
        if let website = nonEmpty(card.website) {
            lines.append("URL:\(escapedText(website))")
        }
        if let address = nonEmpty(card.address) {
            // ADR 用分号分段；整段地址放入 street 段，省略其余。
            lines.append("ADR;TYPE=WORK:;;\(escapedText(address));;;;")
        }

        lines.append("END:VCARD")
        return lines.joined(separator: "\r\n")
    }

    /// 导出时的临时文件写入失败。
    enum ExportError: LocalizedError {
        case writeFailed(underlying: Error)

        var errorDescription: String? {
            "无法生成 vCard 文件，请检查设备存储空间后重试。"
        }
    }

    /// 把名片写成真正的 `.vcf` 文件并返回可分享的 URL。
    ///
    /// `ShareLink(item: URL)` 分享的是文件本身，而不是一段文本；接收方可以直接导入通讯录。
    static func temporaryFileURL(for card: BusinessCard) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamCardExports", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("\(safeFileName(for: card)).vcf")
            guard let data = vCard(from: card).data(using: .utf8) else {
                throw ExportError.writeFailed(underlying: CocoaError(.fileWriteInapplicableStringEncoding))
            }
            try data.write(to: url, options: .atomic)
            return url
        } catch let error as ExportError {
            throw error
        } catch {
            throw ExportError.writeFailed(underlying: error)
        }
    }

    /// 文件名只保留字母、数字、汉字与少量安全符号，避免路径分隔符。
    private static func safeFileName(for card: BusinessCard) -> String {
        let raw = nonEmpty(card.name) ?? "contact"
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ ")).union(.init(charactersIn: "·"))
        let filtered = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let name = String(filtered).trimmingCharacters(in: .whitespaces)
        let limited = String(name.prefix(40))
        return limited.isEmpty ? "contact" : limited
    }

    /// 去掉首尾空白后，空串返回 `nil`。
    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// vCard 3.0 文本值转义：`\` → `\\`，换行 → `\n`，`;` → `\;`，`,` → `\,`。
    ///
    /// 顺序敏感：必须先转义反斜杠，再处理换行（先 `\r\n`、后单独的 `\r` / `\n`），
    /// 否则会产生双重转义。不删除任何用户输入字符。
    private static func escapedText(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
    }
}
