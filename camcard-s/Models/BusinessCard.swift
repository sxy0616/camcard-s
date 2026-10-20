import Foundation

/// 名片在“识别 → 人工校正 → 保存”流程中的状态。
///
/// - `pending`：仅保存了扫描/导入的图片，尚未完成字段识别与人工校正，即“待识别”。
/// - `recognized`：已完成字段识别或人工填写。
enum RecognitionStatus: String, Codable, Hashable {
    case pending
    case recognized
}

/// 一张名片的完整结构化记录。
///
/// 设计原则：
/// - 除 `id` / `createdAt` / `tags` / `recognitionStatus` 外，其余字段均可为空，体现 OCR 与人工校正的不确定性。
/// - `ocrRawText` 保留 OCR 的原始输出，用于后续字段解析与错误分析，不参与字段语义。
/// - 不在此层处理图片加载，`originalImagePath` / `processedImagePath` 仅作为路径字符串，留待后续阶段接入。
/// - `Identifiable` / `Hashable` 便于 SwiftUI 列表与导航使用。
struct BusinessCard: Identifiable, Hashable, Codable {

    /// 唯一标识，新增名片时自动生成。
    let id: UUID

    /// 原始拍摄/导入图片的本地路径，本阶段不使用，留作后续接入。
    var originalImagePath: String?

    /// 经区域检测与校正后的图片路径，本阶段不使用，留作后续接入。
    var processedImagePath: String?

    var name: String?
    var company: String?
    var jobTitle: String?
    var mobile: String?
    var phone: String?
    var email: String?
    var website: String?
    var address: String?

    /// OCR 原始文本（未做字段解析）。`nil` 表示尚未进行识别。
    var ocrRawText: String?

    /// 识别状态。默认视为已识别；由扫描流程新建的名片显式标记为 `pending`（待识别）。
    var recognitionStatus: RecognitionStatus

    /// 标签数组，默认为空。本阶段已建模，便于后续 W5 实现标签管理。
    var tags: [String]

    /// 自由备注，允许为空。
    var notes: String?

    /// 创建时间，新增名片时自动赋值。
    var createdAt: Date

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
        createdAt: Date = Date()
    ) {
        self.id = id
        self.originalImagePath = originalImagePath
        self.processedImagePath = processedImagePath
        self.name = name
        self.company = company
        self.jobTitle = jobTitle
        self.mobile = mobile
        self.phone = phone
        self.email = email
        self.website = website
        self.address = address
        self.ocrRawText = ocrRawText
        self.recognitionStatus = recognitionStatus
        self.tags = tags
        self.notes = notes
        self.createdAt = createdAt
    }

    /// 由人工校正后的字段构造名片：把 `ContactFields` 映射为结构化字段，状态置为已识别。
    ///
    /// 这是“概率性 AI 输出 → 可靠软件数据”的落地点：字段来自用户确认后的 `ContactFields`，
    /// 空字段保持 `nil`，OCR 原始文本仍保留用于后续错误分析。
    init(imagePath: String?, rawText: String?, fields: ContactFields, createdAt: Date = Date()) {
        self.init(
            originalImagePath: imagePath,
            name: fields.name,
            company: fields.company,
            jobTitle: fields.jobTitle,
            mobile: fields.mobile,
            phone: fields.phone,
            email: fields.email,
            website: fields.website,
            address: fields.address,
            ocrRawText: rawText,
            recognitionStatus: .recognized,
            createdAt: createdAt
        )
    }
}
