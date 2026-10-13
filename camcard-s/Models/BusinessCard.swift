import Foundation

/// 一张名片的完整结构化记录。
///
/// 设计原则：
/// - 除 `id` / `createdAt` / `tags` 外，其余字段均可为空，体现 OCR 与人工校正的不确定性。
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
        self.tags = tags
        self.notes = notes
        self.createdAt = createdAt
    }
}
