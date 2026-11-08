import Foundation

/// 从 OCR 原始文本解析出的结构化联系人字段。
///
/// 每个字段都可为 `nil`，表示“名片上无法确认”。解析结果**只来自名片上实际出现的信息**，
/// 不会因为“名片通常都有官网”之类的先验而补全。
struct ContactFields: Equatable {
    var name: String?
    var company: String?
    var jobTitle: String?
    var mobile: String?
    var phone: String?
    var email: String?
    var website: String?
    var address: String?
}

/// 将 OCR 原始文本解析为结构化联系人字段的**规则解析器**。
///
/// 设计要点：
/// - 纯规则、无大模型、可离线、结果可复现，便于单元测试与错误分析。
/// - **绝不臆造**：无法确认的字段返回 `nil`；标签无法判断归属的号码（如传真号）宁可丢弃也不误填。
/// - 本解析器只承担“AI 结构化”环节，其结果仍需人工校正后才是最终数据（Human-in-the-Loop）。
struct BusinessCardFieldParser {

    /// 解析入口：输入 OCR 原始文本，输出结构化字段（未确认者为 `nil`）。
    func parse(_ rawText: String) -> ContactFields {
        var fields = ContactFields()

        let lines = rawText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // 第一遍：可直接判定的邮箱 / 网址 / 带标签的电话号码。
        var leftovers: [String] = []
        for line in lines {
            var recognized = false

            if fields.email == nil, let email = Self.firstMatch(of: Self.emailRegex, in: line) {
                fields.email = email
                recognized = true
            }
            if fields.website == nil, let site = Self.website(in: line) {
                fields.website = site
                recognized = true
            }
            if let (kind, number) = Self.labelledPhone(in: line) {
                recognized = true
                switch kind {
                case .mobile: if fields.mobile == nil { fields.mobile = number }
                case .office: if fields.phone == nil { fields.phone = number }
                case .fax: break // 数据模型无传真字段：丢弃，绝不误填为手机/办公电话
                }
            }

            if !recognized { leftovers.append(line) }
        }

        // 第二遍：地址。
        var rest: [String] = []
        for line in leftovers {
            if fields.address == nil, let address = Self.address(in: line) {
                fields.address = address
            } else {
                rest.append(line)
            }
        }

        // 第三遍：公司 / 职位 / 姓名。
        var companyCandidates: [(line: String, score: Int)] = []
        var titleCandidates: [String] = []
        var nameCandidates: [String] = []

        for line in rest {
            // 形如“Professor David Chen”：前缀为头衔，其余为人名。
            // 形如“Dr. Sarah Johnson”：仅剥离敬称，其余仍为人名。
            let (titlePrefix, remainder, didStrip) = Self.splitLeadingTitlePrefixes(line)
            if didStrip, let personName = Self.personName(in: remainder) {
                if fields.name == nil { fields.name = personName }
                if fields.jobTitle == nil, !titlePrefix.isEmpty { fields.jobTitle = titlePrefix }
                continue
            }

            // 无标签的纯号码：依次填入手机 / 办公电话。
            if Self.isBarePhoneNumber(line) {
                let number = Self.normalizedNumber(line)
                if fields.mobile == nil { fields.mobile = number }
                else if fields.phone == nil { fields.phone = number }
                continue
            }

            // 缩写机构/公司（全大写 2~5 字母，如 MIT、IBM、NASA）。
            // 需先排除职称缩写（CEO/CTO/CFO/COO），它们由下方 isTitleLine 处理。
            if Self.isAcronymCompany(line), !Self.isTitleLine(line) {
                companyCandidates.append((line, 2))
                continue
            }

            // 公司（按关键词强度打分）。
            let score = Self.companyScore(line)
            if score > 0 {
                companyCandidates.append((line, score))
                continue
            }

            // 独立职位行。
            if Self.isTitleLine(line) {
                titleCandidates.append(line)
                continue
            }

            // 人名。
            if let personName = Self.personName(in: line) {
                nameCandidates.append(personName)
            }
            // 其余无法归属的行：忽略，不写入任何字段。
        }

        if fields.company == nil {
            fields.company = Self.bestCompany(from: companyCandidates)
        }
        if fields.jobTitle == nil {
            fields.jobTitle = titleCandidates.first
        }
        if fields.name == nil {
            fields.name = nameCandidates.first
        }

        return fields
    }

    // MARK: - 正则与匹配

    private static let emailRegex = try! NSRegularExpression(
        pattern: "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"
    )

    private static let numberRegex = try! NSRegularExpression(
        pattern: "\\+?\\d[\\d\\s\\-().]{4,}\\d"
    )

    private static func firstMatch(of regex: NSRegularExpression, in text: String) -> String? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let matchRange = Range(match.range, in: text) else {
            return nil
        }
        return String(text[matchRange])
    }

    // MARK: - 电话

    private enum PhoneKind { case mobile, office, fax }

    private static let mobileLabels = ["mobile", "手机", "移动电话", "手机号", "手机号码", "cell", "mob"]
    private static let faxLabels = ["fax", "传真"]
    private static let officeLabels = ["tel", "telephone", "电话", "办公", "座机", "公司电话", "工作电话", "office", "work"]

    private static func labelledPhone(in line: String) -> (PhoneKind, String)? {
        let lower = line.lowercased()
        let kind: PhoneKind
        if mobileLabels.contains(where: { lower.contains($0) }) {
            kind = .mobile
        } else if faxLabels.contains(where: { lower.contains($0) }) {
            kind = .fax
        } else if officeLabels.contains(where: { lower.contains($0) }) {
            kind = .office
        } else {
            return nil
        }
        guard let number = firstNumber(in: line) else { return nil }
        return (kind, number)
    }

    private static func firstNumber(in text: String) -> String? {
        guard let raw = firstMatch(of: numberRegex, in: text) else { return nil }
        guard raw.filter(\.isNumber).count >= 7 else { return nil }
        return normalizedNumber(raw)
    }

    private static func normalizedNumber(_ text: String) -> String {
        text.split(whereSeparator: { $0 == " " || $0 == "\t" })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    private static func isBarePhoneNumber(_ line: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "0123456789+-(). ")
        guard line.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }
        return line.filter(\.isNumber).count >= 7
    }

    // MARK: - 网址

    private static let websiteLabels = ["website", "网址", "homepage", "home page", "url", "web", "站点"]
    private static let commonTLDs: Set<String> = [
        "com", "cn", "org", "net", "edu", "gov", "io", "co", "me", "info",
        "xyz", "tech", "app", "dev", "ai", "top", "vip", "cc", "us", "uk", "de", "jp"
    ]

    private static func website(in line: String) -> String? {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,、|；;"))
        for rawToken in line.components(separatedBy: separators) {
            var token = strippingWebsiteLabel(rawToken.trimmingCharacters(in: .whitespaces))
            token = token.trimmingCharacters(in: CharacterSet(charactersIn: "。.,;:：、"))
            guard !token.isEmpty, !token.contains("@") else { continue }

            let lower = token.lowercased()
            let host = lower
                .replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
            let hostOnly = host.split(separator: "/").first.map(String.init) ?? host
            let components = hostOnly.split(separator: ".")
            guard components.count >= 2, let tld = components.last.map({ $0.lowercased() }) else { continue }

            if lower.hasPrefix("www.") || lower.hasPrefix("http") || commonTLDs.contains(tld) {
                return token
            }
        }
        return nil
    }

    private static func strippingWebsiteLabel(_ token: String) -> String {
        let lower = token.lowercased()
        for label in websiteLabels where lower.hasPrefix(label) {
            return String(token.dropFirst(label.count))
                .trimmingCharacters(in: CharacterSet(charactersIn: ":： \t"))
        }
        return token
    }

    // MARK: - 地址

    private static let addressLabels = ["地址", "address", "add:", "add."]
    private static let postalLabels = ["邮编", "postal", "zip"]
    private static let streetKeywords = [
        "road", "street", "ave", "avenue", "blvd", "boulevard", "lane", "drive", "court",
        "suite", "floor", "bldg", "building", "district", "province", "country"
    ]
    private static let cjkAddressMarkers: [String] = [
        "省", "市", "区", "县", "镇", "路", "街", "道", "号", "楼", "室", "栋", "幢", "大厦", "广场", "大道", "巷", "弄", "村"
    ]

    private static func address(in line: String) -> String? {
        guard looksLikeAddress(line) else { return nil }
        let lower = line.lowercased()
        var value = line
        for label in addressLabels where lower.hasPrefix(label) {
            value = String(value.dropFirst(label.count))
            break
        }
        return value.trimmingCharacters(in: CharacterSet(charactersIn: ":： \t"))
    }

    /// 地址判定：需带明确地址/邮编标签，或“数字 + 中文地址标记 / 英文街道词”。
    /// 数字约束可避免把 “City Hospital” 这类无门牌号的行误判为地址。
    private static func looksLikeAddress(_ line: String) -> Bool {
        let lower = line.lowercased()
        if (addressLabels + postalLabels).contains(where: { lower.hasPrefix($0) }) {
            return true
        }
        guard line.contains(where: { $0.isNumber }) else { return false }
        return cjkAddressMarkers.contains(where: { line.contains($0) })
            || streetKeywords.contains(where: { lower.contains($0) })
    }

    // MARK: - 公司 / 职位 / 姓名

    private static let strongCompanyKeywords = [
        "公司", "集团", "有限", "大学", "学院", "研究院", "研究所", "银行", "医院",
        "university", "inc", "corp", "corporation", "ltd", "limited", "llc", "gmbh",
        "technologies", "technology", "holdings", "bank", "hospital", "institute", "company", "co."
    ]
    private static let weakCompanyKeywords = [
        "school", "college", "department", "faculty", "consulting", "studio", "laboratory", "academy"
    ]

    private static func companyScore(_ line: String) -> Int {
        let lower = line.lowercased()
        if strongCompanyKeywords.contains(where: { lower.contains($0) }) { return 2 }
        if weakCompanyKeywords.contains(where: { lower.contains($0) }) { return 1 }
        return 0
    }

    /// 公司候选：分数最高者优先，同分取先出现者。
    private static func bestCompany(from candidates: [(line: String, score: Int)]) -> String? {
        var best: (line: String, score: Int)?
        for candidate in candidates {
            if best == nil || candidate.score > best!.score {
                best = candidate
            }
        }
        return best?.line
    }

    /// 缩写机构/公司：整行全大写拉丁字母、长度 2~5（如 MIT、IBM、NASA）。
    /// 这类缩写无法靠关键词表覆盖，但作为独立一行通常是机构/公司而非人名
    /// （人名需要 2~4 个词），职称缩写（CEO 等）已在调用处排除。
    private static func isAcronymCompany(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard (2...5).contains(trimmed.count) else { return false }
        return trimmed.allSatisfy { $0.isLetter && $0.isUppercase }
    }

    private static let titleKeywords = [
        "教授", "副教授", "讲师", "教师", "老师", "导师", "经理", "总监", "主管", "主任",
        "院长", "校长", "董事", "总裁", "工程师", "设计师", "顾问", "秘书", "助理", "专员", "组长",
        "ceo", "cto", "cfo", "coo", "president", "professor", "manager", "director",
        "engineer", "consultant", "specialist", "supervisor", "architect", "analyst", "scientist", "dean", "chair",
        "cardiologist", "physician", "surgeon", "researcher", "coordinator", "accountant", "attorney", "principal", "founder"
    ]

    private static func isTitleLine(_ line: String) -> Bool {
        let lower = line.lowercased()
        return titleKeywords.contains(where: { lower.contains($0) })
    }

    private static let honorifics: Set<String> = [
        "dr", "dr.", "mr", "mr.", "mrs", "mrs.", "ms", "ms.", "miss", "先生", "女士", "小姐"
    ]
    private static let leadingTitles: Set<String> = [
        "prof", "prof.", "professor", "博士", "教授", "副教授", "老师", "教师", "导师"
    ]

    /// 分离行首的敬称与头衔：敬称（Mr./Dr.）直接剥离，头衔（Professor/教授）作为职位前缀返回。
    /// 返回的 `didStrip` 表示是否真的剥离了行首词，用于区分“剥离”与“仅做空白归一化”。
    private static func splitLeadingTitlePrefixes(_ line: String) -> (titlePrefix: String, remainder: String, didStrip: Bool) {
        var words = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var titles: [String] = []
        var didStrip = false

        while let first = words.first {
            let lower = first.lowercased()
            let bare = lower.trimmingCharacters(in: CharacterSet(charactersIn: ".:"))
            if honorifics.contains(lower) || honorifics.contains(bare) {
                words.removeFirst()
                didStrip = true
                continue
            }
            if leadingTitles.contains(lower) || leadingTitles.contains(bare) {
                titles.append(first)
                words.removeFirst()
                didStrip = true
                continue
            }
            break
        }

        return (titles.joined(separator: " "), words.joined(separator: " "), didStrip)
    }

    private static let nameStopwords: Set<String> = [
        "email", "e-mail", "mail", "mobile", "tel", "telephone", "phone", "fax",
        "address", "add", "website", "web", "url", "www", "http", "https", "com", "cn", "org", "net",
        // 常见名片装饰文本，避免被误判为人名（“Business Card” 之类）。
        "business", "card", "name", "title"
    ]

    /// 判断并返回人名（去掉敬称/头衔后的内容）。无法确认时返回 `nil`，不猜测。
    private static func personName(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.rangeOfCharacter(from: .decimalDigits) == nil else { return nil }

        // 中文姓名：2~5 个汉字（允许间隔号）。
        let compact = trimmed.filter { !$0.isWhitespace }
        if compact.allSatisfy({ isHan($0) || $0 == "·" || $0 == "•" }) {
            let hanCount = compact.filter(isHan).count
            return (2...5).contains(hanCount) ? trimmed : nil
        }

        // 英文姓名：2~4 个词，均为拉丁词且首字母大写。单个单词不足以确认，返回 nil。
        let words = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard (2...4).contains(words.count) else { return nil }
        guard words.allSatisfy({ isLatinWord($0) }) else { return nil }
        guard !words.contains(where: { nameStopwords.contains($0.lowercased()) }) else { return nil }
        return trimmed
    }

    private nonisolated static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) }
    }

    private static func isLatinWord(_ word: String) -> Bool {
        guard word.count >= 2, let first = word.first, first.isUppercase else { return false }
        return word.allSatisfy { $0.isLetter || $0 == "'" || $0 == "-" || $0 == "." }
    }
}
