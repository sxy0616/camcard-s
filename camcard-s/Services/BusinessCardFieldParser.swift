import Foundation

/// 从 OCR 原始文本解析出的结构化联系人字段。
///
/// 每个字段都可为 `nil`，表示“名片上无法确认”。解析结果**只来自名片上实际出现的信息**，
/// 不会因为“名片通常都有官网”之类的先验而补全。
///
/// 联系方式为多值：`phones` / `emails` 是事实源，`mobile` / `phone` / `fax` / `email`
/// 是兼容既有调用方的单值访问器（取第一条对应类型）。
struct ContactFields: Equatable {
    var name: String?
    var company: String?
    var jobTitle: String?
    var website: String?
    var address: String?
    var phones: [PhoneEntry]
    var emails: [String]

    init(
        name: String? = nil,
        company: String? = nil,
        jobTitle: String? = nil,
        mobile: String? = nil,
        phone: String? = nil,
        email: String? = nil,
        website: String? = nil,
        address: String? = nil,
        phones: [PhoneEntry] = [],
        emails: [String] = []
    ) {
        self.name = name
        self.company = company
        self.jobTitle = jobTitle
        self.website = website
        self.address = address

        var phoneValues: [PhoneEntry] = []
        if let mobile = Self.nonEmpty(mobile) {
            phoneValues.append(PhoneEntry(label: .mobile, number: mobile))
        }
        if let phone = Self.nonEmpty(phone) {
            phoneValues.append(PhoneEntry(label: .work, number: phone))
        }
        phoneValues.append(contentsOf: phones.filter { Self.nonEmpty($0.number) != nil })
        self.phones = phoneValues

        var emailValues: [String] = []
        if let email = Self.nonEmpty(email) {
            emailValues.append(email)
        }
        emailValues.append(contentsOf: emails.compactMap(Self.nonEmpty))
        self.emails = emailValues
    }

    var mobile: String? {
        get { phones.first(where: { $0.label == .mobile })?.number }
        set { replacePrimaryPhone(label: .mobile, with: newValue) }
    }

    var phone: String? {
        get { phones.first(where: { $0.label == .work })?.number }
        set { replacePrimaryPhone(label: .work, with: newValue) }
    }

    var fax: String? {
        get { phones.first(where: { $0.label == .fax })?.number }
        set { replacePrimaryPhone(label: .fax, with: newValue) }
    }

    var email: String? {
        get { emails.first }
        set {
            if let value = Self.nonEmpty(newValue) {
                if emails.isEmpty {
                    emails = [value]
                } else {
                    emails[0] = value
                }
            } else if !emails.isEmpty {
                emails.removeFirst()
            }
        }
    }

    /// 是否至少填写了一个字段（空表单保存时用于标记“待补录”）。
    var hasAnyValue: Bool {
        let textFields = [name, company, jobTitle, website, address]
        if textFields.contains(where: { Self.nonEmpty($0) != nil }) { return true }
        if phones.contains(where: { Self.nonEmpty($0.number) != nil }) { return true }
        return emails.contains(where: { Self.nonEmpty($0) != nil })
    }

    private mutating func replacePrimaryPhone(label: PhoneLabel, with value: String?) {
        if let value = Self.nonEmpty(value) {
            if let index = phones.firstIndex(where: { $0.label == label }) {
                phones[index].number = value
            } else {
                phones.insert(PhoneEntry(label: label, number: value), at: 0)
            }
        } else if let index = phones.firstIndex(where: { $0.label == label }) {
            phones.remove(at: index)
        }
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// 将 OCR 原始文本解析为结构化联系人字段的**规则解析器**。
///
/// 设计要点：
/// - 纯规则、无大模型、可离线、结果可复现，便于单元测试与错误分析。
/// - **绝不臆造**：无法确认的字段返回 `nil`；无标签号码保留为 `.other`，不按出现顺序猜“手机/办公”。
/// - 统一剥离名片上的字段标签（`Company:` / `Title:` / `Addr:` 等），标签不进入字段值。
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
        // 同一行出现多个邮箱或多个号码时全部保留（多值名片很常见）。
        var leftovers: [String] = []
        for line in lines {
            var recognized = false

            for email in Self.matches(of: Self.emailRegex, in: line) {
                Self.appendEmail(email, to: &fields.emails)
                recognized = true
            }
            if let site = Self.website(in: line) {
                if fields.website == nil { fields.website = site }
                recognized = true
            }
            if let (kind, numbers) = Self.labelledPhones(in: line) {
                for number in numbers {
                    Self.appendPhone(number, label: kind, to: &fields.phones)
                }
                recognized = true
            }

            if !recognized { leftovers.append(line) }
        }

        // 第二遍：地址；同时丢弃无对应字段的元数据行（部门/邮编），避免污染姓名与地址。
        var rest: [String] = []
        for line in leftovers {
            guard let stripped = Self.strippingFieldLabels(line) else { continue }
            if let address = Self.address(in: stripped) {
                if fields.address == nil { fields.address = address }
            } else {
                rest.append(stripped)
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

            // 无标签的号码：保留为“未标注电话”，不再按出现顺序猜手机/办公。
            if Self.isBarePhoneNumber(line) {
                Self.appendPhone(Self.normalizedNumber(line), label: .other, to: &fields.phones)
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

        // 同图一致性纠错：OCR 可能把邮箱域名多/少打一个字母（如 zhillian / zhilian）。
        // 仅当与名片上的官网域名只差一个字符时对齐，且不改变用户名部分。
        if let site = fields.website {
            fields.emails = fields.emails.map { Self.correctedEmailDomain($0, website: site) }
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

    private static func matches(of regex: NSRegularExpression, in text: String) -> [String] {
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }

    // MARK: - 电话

    private static let mobileLabels = ["mobile", "手机", "移动电话", "手机号", "手机号码", "cell", "mob"]
    private static let faxLabels = ["fax", "传真"]
    private static let officeLabels = ["tel", "telephone", "电话", "办公", "座机", "公司电话", "工作电话", "office", "work"]

    private static func labelledPhones(in line: String) -> (PhoneLabel, [String])? {
        let lower = line.lowercased()
        let label: PhoneLabel
        if mobileLabels.contains(where: { lower.contains($0) }) {
            label = .mobile
        } else if faxLabels.contains(where: { lower.contains($0) }) {
            label = .fax
        } else if officeLabels.contains(where: { lower.contains($0) }) {
            label = .work
        } else {
            return nil
        }
        let numbers = numbers(in: line)
        guard !numbers.isEmpty else { return nil }
        return (label, numbers)
    }

    private static func numbers(in text: String) -> [String] {
        matches(of: numberRegex, in: text).compactMap { raw in
            guard raw.filter(\.isNumber).count >= 7 else { return nil }
            return normalizedNumber(raw)
        }
    }

    private static func normalizedNumber(_ text: String) -> String {
        text.split(whereSeparator: { $0 == " " || $0 == "\t" })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    private static func appendPhone(_ number: String, label: PhoneLabel, to phones: inout [PhoneEntry]) {
        let digits = number.filter(\.isNumber)
        guard !digits.isEmpty else { return }
        guard !phones.contains(where: { $0.number.filter(\.isNumber) == digits }) else { return }
        phones.append(PhoneEntry(label: label, number: number))
    }

    private static func appendEmail(_ email: String, to emails: inout [String]) {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !emails.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        emails.append(trimmed)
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

    /// 取网站的主机名（去掉协议、`www.`、路径与末尾标点），用于邮箱域名一致性校验。
    private static func websiteHost(_ website: String) -> String {
        var host = website.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        host = host.replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
        host = host.split(separator: "/").first.map(String.init) ?? host
        host = host.trimmingCharacters(in: CharacterSet(charactersIn: "。.,;:：、"))
        if host.hasPrefix("www.") {
            host.removeFirst(4)
        }
        return host
    }

    /// 只修正“域名比官网多/少一个字符”的 OCR 错字，例如 `zhillian` → `zhilian`。
    /// 不改变用户名部分，也不做模糊匹配；其余情况原样返回。
    private static func correctedEmailDomain(_ email: String, website: String) -> String {
        let parts = email.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return email }
        let local = String(parts[0])
        let domain = String(parts[1])
        let host = websiteHost(website)
        guard !local.isEmpty, !host.isEmpty,
              domain.lowercased() != host,
              shareTLD(domain.lowercased(), host),
              isSingleExtraCharacter(domain.lowercased(), host) || isSingleExtraCharacter(host, domain.lowercased())
        else {
            return email
        }
        return "\(local)@\(host)"
    }

    private static func shareTLD(_ lhs: String, _ rhs: String) -> Bool {
        lhs.split(separator: ".").last?.lowercased() == rhs.split(separator: ".").last?.lowercased()
    }

    /// `longer` 是否只比 `shorter` 多一个字符（插入一个字符即可得到 `longer`）。
    private static func isSingleExtraCharacter(_ longer: String, _ shorter: String) -> Bool {
        guard longer.count == shorter.count + 1 else { return false }
        var longIndex = longer.startIndex
        var shortIndex = shorter.startIndex
        var skipped = false
        while longIndex < longer.endIndex {
            if shortIndex < shorter.endIndex, longer[longIndex] == shorter[shortIndex] {
                longIndex = longer.index(after: longIndex)
                shortIndex = shorter.index(after: shortIndex)
            } else if skipped {
                return false
            } else {
                skipped = true
                longIndex = longer.index(after: longIndex)
            }
        }
        return skipped
    }

    // MARK: - 标签剥离

    /// 名片上常见但模型没有对应字段、必须整行忽略的标签（部门、邮编）。
    private static let ignorableLabels = [
        "dept:", "dept：", "department:", "department：", "部门：", "部门:",
        "zip:", "zip：", "zip code:", "postal:", "postal code:", "邮编：", "邮编:"
    ]

    /// 需要剥离后继续参与公司/职位/姓名判断的标签。
    private static let valueLabels = [
        "company:", "company：", "公司：", "公司:", "org:", "org：", "organization:",
        "title:", "title：", "职位：", "职位:", "position:", "name:", "name：", "姓名：", "姓名:"
    ]

    /// 去掉行首字段标签。
    /// - 返回 `nil` 表示该行是模型无关的元数据，应整行忽略。
    /// - 返回去标签后的文本，供后续公司/职位/姓名判定使用。
    private static func strippingFieldLabels(_ line: String) -> String? {
        let lower = line.lowercased()
        if ignorableLabels.contains(where: { lower.hasPrefix($0) }) {
            return nil
        }
        for label in valueLabels where lower.hasPrefix(label) {
            return String(line.dropFirst(label.count))
                .trimmingCharacters(in: CharacterSet(charactersIn: ":： \t"))
        }
        return line
    }

    // MARK: - 地址

    private static let addressLabels = ["地址", "address", "addr:", "addr：", "add:", "add."]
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

        // 中文姓名：行首 2~5 个汉字；允许尾部夹杂 OCR 噪声（如“王小明 BB”）。
        let characters = Array(trimmed)
        var hanCount = 0
        while hanCount < characters.count, isHan(characters[hanCount]) {
            hanCount += 1
        }
        if (2...5).contains(hanCount) {
            let remainder = String(characters[hanCount...]).trimmingCharacters(in: .whitespaces)
            // 仅当尾部不再包含汉字时才接受，避免把“上海智联科技有限公司”这类长公司名截断成姓名。
            if !remainder.contains(where: isHan) {
                return String(characters[0..<hanCount])
            }
        }

        // 间隔号分隔的中文姓名（如“阿卜杜拉·买买提”）仍按整行纯中文处理。
        let compact = trimmed.filter { !$0.isWhitespace }
        if compact.allSatisfy({ isHan($0) || $0 == "·" || $0 == "•" }) {
            let hanTotal = compact.filter(isHan).count
            return (2...5).contains(hanTotal) ? trimmed : nil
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
