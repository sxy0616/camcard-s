import Foundation

/// 预览与测试用的虚构名片样本。
///
/// 注意：这些数据仅在 SwiftUI Preview / 单元测试中通过 `CardStore.loadSampleData()` 注入，
/// 真实 App 启动时不会加载。空名片夹的真实启动状态见 `ContentView` 的空状态分支。
enum PreviewSamples {
    static let cards: [BusinessCard] = [
        BusinessCard(
            name: "陈大卫",
            company: "ABC 科技",
            jobTitle: "技术总监",
            mobile: "+86 138 0000 0001",
            phone: "+86 21 6000 0001",
            email: "david.chen@example.com",
            website: "www.example.com",
            address: "上海市浦东新区世纪大道 1 号",
            tags: ["客户", "技术"],
            notes: "2026 移动计算大会结识",
            createdAt: Date(timeIntervalSince1970: 1_762_000_000)
        ),
        BusinessCard(
            name: "Jordan Lee",
            company: "Lee Consulting",
            jobTitle: "Senior Consultant",
            mobile: "+1 415 555 0142",
            email: "jordan@leeconsulting.com",
            tags: ["Partner"],
            createdAt: Date(timeIntervalSince1970: 1_762_500_000)
        ),
        BusinessCard(
            name: "朱宏明",
            company: "同济大学",
            jobTitle: "教授",
            mobile: nil,
            phone: "+86 21 6598 0000",
            email: "zhuhm@tongji.edu.cn",
            website: nil,
            address: "上海市杨浦区四平路 1239 号",
            tags: ["教授", "学术"],
            notes: nil,
            createdAt: Date(timeIntervalSince1970: 1_761_500_000)
        ),
        BusinessCard(
            // 缺失大量字段的极端样例，用于验证空值处理
            name: nil,
            company: "初创公司",
            jobTitle: nil,
            mobile: nil,
            phone: nil,
            email: nil,
            website: nil,
            address: nil,
            tags: [],
            notes: nil,
            createdAt: Date(timeIntervalSince1970: 1_763_000_000)
        )
    ]

    /// 一张“待识别”名片：仅保存了扫描图片，字段尚未识别。用于预览状态徽标与详情提示。
    static let pendingCard = BusinessCard(
        originalImagePath: nil,
        recognitionStatus: .pending,
        createdAt: Date(timeIntervalSince1970: 1_763_500_000)
    )
}
