import Foundation

/// 名片在“识别 → 人工校正 → 保存”流程中的状态。
///
/// - `pending`：仅保存了扫描/导入的图片，或字段全空，尚未完成补录，即“待识别 / 待补录”。
/// - `recognized`：已完成字段识别或人工填写。
enum RecognitionStatus: String, Codable, Hashable {
    case pending
    case recognized
}

/// 一张名片的完整结构化记录。
///
/// 设计原则：
/// - 除 `id` / `createdAt` / `tags` / `recognitionStatus` 外，其余字段均可为空，体现 OCR 与人工校正的不确定性。
/// - 联系方式为多值：`phones` / `emails` 是唯一事实源；`mobile` / `phone` / `fax` / `email`
///   是兼容旧代码与界面展示的计算属性（取第一条对应类型），读写均落到数组上。
/// - `ocrRawText` 保留 OCR 的原始输出，用于后续字段解析与错误分析，不参与字段语义。
/// - 不在此层处理图片加载，`originalImagePath` / `processedImagePath` 仅作为路径字符串。
/// - `Identifiable` / `Hashable` 便于 SwiftUI 列表与导航使用。
struct BusinessCard: Identifiable, Hashable, Codable {

    /// 唯一标识，新增名片时自动生成。
    let id: UUID

    /// 原始拍摄/导入图片的本地路径。
    var originalImagePath: String?

    /// 经区域检测与校正后的图片路径。
    var processedImagePath: String?

    var name: String?
    var company: String?
    var jobTitle: String?

    /// 全部电话号码（手机/办公/传真/未标注）。唯一事实源。
    var phones: [PhoneEntry]

    /// 全部邮箱。唯一事实源；第一个视为主要邮箱。
    var emails: [String]

    var website: String?
    var address: String?

    /// OCR 原始文本（未做字段解析）。`nil` 表示尚未进行识别。
    var ocrRawText: String?

    /// 识别状态。默认视为已识别；由扫描流程新建且字段全空的名片标记为 `pending`（待补录）。
    var recognitionStatus: RecognitionStatus

    /// 标签数组，默认为空。
    var tags: [String]

    /// 自由备注，允许为空。
    var notes: String?

    /// 创建时间，新增名片时自动赋值。
    var createdAt: Date

    // MARK: - 兼容单值访问

    /// 第一个手机号。写入时替换首个手机号；空串或 `nil` 表示删除首个手机号。
    var mobile: String? {
        get { phones.first(where: { $0.label == .mobile })?.number }
        set { replacePrimaryPhone(label: .mobile, with: newValue) }
    }

    /// 第一个办公电话。
    var phone: String? {
        get { phones.first(where: { $0.label == .work })?.number }
        set { replacePrimaryPhone(label: .work, with: newValue) }
    }

    /// 第一个传真号。
    var fax: String? {
        get { phones.first(where: { $0.label == .fax })?.number }
        set { replacePrimaryPhone(label: .fax, with: newValue) }
    }

    /// 主要邮箱（第一个）。
    var email: String? {
        get { emails.first }
        set {
            let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let trimmed, !trimmed.isEmpty {
                if emails.isEmpty {
                    emails = [trimmed]
                } else {
                    emails[0] = trimmed
                }
            } else if !emails.isEmpty {
                emails.removeFirst()
            }
        }
    }

    /// 拨号/短信优先号码：手机 → 办公电话 → 任意电话。
    var primaryPhone: String? {
        mobile ?? phone ?? phones.first?.number
    }

    /// 是否至少有一个有效字段（用于决定保存后是“已识别”还是“待补录”）。
    var hasAnyContactField: Bool {
        let textFields = [name, company, jobTitle, website, address]
        if textFields.contains(where: { $0?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }) {
            return true
        }
        if phones.contains(where: { !$0.number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return true
        }
        return emails.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    private mutating func replacePrimaryPhone(label: PhoneLabel, with value: String?) {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            if let index = phones.firstIndex(where: { $0.label == label }) {
                phones[index].number = trimmed
            } else {
                phones.insert(PhoneEntry(label: label, number: trimmed), at: 0)
            }
        } else if let index = phones.firstIndex(where: { $0.label == label }) {
            phones.remove(at: index)
        }
    }

    // MARK: - 初始化

    /// 通用初始化器。
    ///
    /// 为兼容既有调用方，仍接受 `mobile` / `phone` / `email` 单值参数：
    /// 非空值会分别生成手机、办公电话条目与首个邮箱，再追加 `phones` / `emails` 中的额外值。
    init(
        id: UUID = UUID(),
        originalImagePath: String? = nil,
        processedImagePath: String? = nil,
        name: String? = nil,
        company: String? = nil,
        jobTitle: String? = nil,
        mobile: String? = nil,
        phone: String? = nil,
        email: String? = nil,
        website: String? = nil,
        address: String? = nil,
        ocrRawText: String? = nil,
        recognitionStatus: RecognitionStatus = .recognized,
        tags: [String] = [],
        notes: String? = nil,
        createdAt: Date = Date(),
        phones: [PhoneEntry] = [],
        emails: [String] = []
    ) {
        self.id = id
        self.originalImagePath = originalImagePath
        self.processedImagePath = processedImagePath
        self.name = name
        self.company = company
        self.jobTitle = jobTitle
        self.website = website
        self.address = address
        self.ocrRawText = ocrRawText
        self.recognitionStatus = recognitionStatus
        self.tags = tags
        self.notes = notes
        self.createdAt = createdAt

        var phoneValues: [PhoneEntry] = []
        if let mobile = Self.nonEmpty(mobile) {
            phoneValues.append(PhoneEntry(label: .mobile, number: mobile))
        }
        if let phone = Self.nonEmpty(phone) {
            phoneValues.append(PhoneEntry(label: .work, number: phone))
        }
        phoneValues.append(contentsOf: phones.filter { !$0.number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        self.phones = phoneValues

        var emailValues: [String] = []
        if let email = Self.nonEmpty(email) {
            emailValues.append(email)
        }
        emailValues.append(contentsOf: emails.compactMap(Self.nonEmpty))
        self.emails = Self.deduplicated(emailValues)
    }

    /// 由人工校正后的字段构造名片。
    ///
    /// 字段全空时标记为 `.pending`（待补录），避免“空白名片看起来已完成识别”；
    /// 任一字段有值则视为已完成识别。
    init(
        imagePath: String?,
        processedImagePath: String? = nil,
        rawText: String?,
        fields: ContactFields,
        createdAt: Date = Date()
    ) {
        self.init(
            originalImagePath: imagePath,
            processedImagePath: processedImagePath,
            name: fields.name,
            company: fields.company,
            jobTitle: fields.jobTitle,
            website: fields.website,
            address: fields.address,
            ocrRawText: rawText,
            recognitionStatus: fields.hasAnyValue ? .recognized : .pending,
            createdAt: createdAt,
            phones: fields.phones,
            emails: fields.emails
        )
    }

    // MARK: - Codable（向后兼容旧版单值 JSON）

    private enum CodingKeys: String, CodingKey {
        case id
        case originalImagePath
        case processedImagePath
        case name
        case company
        case jobTitle
        case mobile
        case phone
        case email
        case website
        case address
        case ocrRawText
        case recognitionStatus
        case tags
        case notes
        case createdAt
        case phones
        case emails
    }

    /// 自定义解码：
    /// - 旧版本 cards.json 只有 `mobile` / `phone` / `email` 单值字段 → 迁移为 phones / emails 数组；
    /// - 旧版本缺少 `ocrRawText` / `recognitionStatus` 时按业务语义给默认值。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        originalImagePath = try container.decodeIfPresent(String.self, forKey: .originalImagePath)
        processedImagePath = try container.decodeIfPresent(String.self, forKey: .processedImagePath)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        company = try container.decodeIfPresent(String.self, forKey: .company)
        jobTitle = try container.decodeIfPresent(String.self, forKey: .jobTitle)
        website = try container.decodeIfPresent(String.self, forKey: .website)
        address = try container.decodeIfPresent(String.self, forKey: .address)
        ocrRawText = try container.decodeIfPresent(String.self, forKey: .ocrRawText)
        recognitionStatus = try container.decodeIfPresent(RecognitionStatus.self, forKey: .recognitionStatus) ?? .recognized
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        createdAt = try container.decode(Date.self, forKey: .createdAt)

        var decodedPhones = try container.decodeIfPresent([PhoneEntry].self, forKey: .phones) ?? []
        var decodedEmails = try container.decodeIfPresent([String].self, forKey: .emails) ?? []

        // 旧版数据：只有单值字段时补进数组，保证升级后不丢联系方式。
        if decodedPhones.isEmpty {
            if let legacyMobile = Self.nonEmpty(try container.decodeIfPresent(String.self, forKey: .mobile)) {
                decodedPhones.append(PhoneEntry(label: .mobile, number: legacyMobile))
            }
            if let legacyPhone = Self.nonEmpty(try container.decodeIfPresent(String.self, forKey: .phone)) {
                decodedPhones.append(PhoneEntry(label: .work, number: legacyPhone))
            }
        }
        if decodedEmails.isEmpty,
           let legacyEmail = Self.nonEmpty(try container.decodeIfPresent(String.self, forKey: .email)) {
            decodedEmails.append(legacyEmail)
        }

        phones = decodedPhones.filter { Self.nonEmpty($0.number) != nil }
        emails = Self.deduplicated(decodedEmails.compactMap(Self.nonEmpty))
    }

    /// 同时写出数组与旧单值键：数组是事实源，旧键保证旧版本客户端仍可读取。
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(originalImagePath, forKey: .originalImagePath)
        try container.encodeIfPresent(processedImagePath, forKey: .processedImagePath)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(company, forKey: .company)
        try container.encodeIfPresent(jobTitle, forKey: .jobTitle)
        try container.encodeIfPresent(website, forKey: .website)
        try container.encodeIfPresent(address, forKey: .address)
        try container.encodeIfPresent(ocrRawText, forKey: .ocrRawText)
        try container.encode(recognitionStatus, forKey: .recognitionStatus)
        try container.encode(tags, forKey: .tags)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(phones, forKey: .phones)
        try container.encode(emails, forKey: .emails)

        // 旧键镜像，便于回退到旧构建读取。
        try container.encodeIfPresent(mobile, forKey: .mobile)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encodeIfPresent(email, forKey: .email)
    }

    // MARK: - 工具

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func deduplicated(_ emails: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for email in emails {
            let key = email.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(email)
        }
        return result
    }
}
