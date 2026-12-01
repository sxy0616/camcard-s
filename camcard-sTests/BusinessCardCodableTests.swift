import XCTest
@testable import camcard_s

/// `BusinessCard` 的 Codable 向后兼容测试。
///
/// 旧版本（8898562）的 cards.json 不包含 `ocrRawText` 与 `recognitionStatus`。
/// 本文件验证：旧版 JSON 可解码、缺失字段的默认值符合业务语义、新版数据可无损往返。
final class BusinessCardCodableTests: XCTestCase {

    // MARK: - 辅助

    /// 旧版本数据结构的手写样例（字段列表与 8898562 的 BusinessCard 定义一一对应，
    /// 不含 ocrRawText / recognitionStatus）。createdAt 使用 JSONEncoder 默认策略：
    /// 自 2001-01-01 起的秒数。
    private func legacyJSONData() throws -> Data {
        let legacyCard: [String: Any] = [
            "id": "11111111-2222-3333-4444-555555555555",
            "originalImagePath": NSNull(),
            "processedImagePath": NSNull(),
            "name": "陈大卫",
            "company": "ABC 科技",
            "jobTitle": "工程师",
            "mobile": "13800001111",
            "phone": NSNull(),
            "email": "david@example.com",
            "website": NSNull(),
            "address": NSNull(),
            "tags": ["客户"],
            "notes": "老客户",
            "createdAt": 700_000_000.0
        ]
        return try JSONSerialization.data(withJSONObject: [legacyCard], options: [.prettyPrinted])
    }

    /// 从 JSON 数组数据中移除每条记录的指定 key（模拟“新版文件缺某字段”）。
    private func dataByRemovingKey(_ key: String, from data: Data) throws -> Data {
        var array = try JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        for index in array.indices {
            array[index].removeValue(forKey: key)
        }
        return try JSONSerialization.data(withJSONObject: array)
    }

    private func fullyPopulatedCard() -> BusinessCard {
        BusinessCard(
            originalImagePath: "/tmp/scan.jpg",
            processedImagePath: nil,
            name: "朱宏明",
            company: "同济大学",
            jobTitle: "教授",
            mobile: "13800001234",
            phone: "021-65980000",
            email: "zhuhongming@tongji.edu.cn",
            website: "https://www.tongji.edu.cn",
            address: "上海市杨浦区四平路1239号",
            ocrRawText: "朱宏明\nProfessor\nTongji University",
            recognitionStatus: .pending,
            tags: ["客户", "VIP"],
            notes: "备注\n第二行",
            createdAt: Date(timeIntervalSinceReferenceDate: 700_000_000)
        )
    }

    // MARK: - 旧版完整 JSON

    /// 旧版完整名片解码成功，且其他字段保持不变。
    func testLegacyJSONWithoutNewFieldsDecodesAndKeepsAllOldFields() throws {
        let cards = try JSONDecoder().decode([BusinessCard].self, from: try legacyJSONData())

        XCTAssertEqual(cards.count, 1)
        let card = try XCTUnwrap(cards.first)
        XCTAssertEqual(card.id, UUID(uuidString: "11111111-2222-3333-4444-555555555555"))
        XCTAssertEqual(card.name, "陈大卫")
        XCTAssertEqual(card.company, "ABC 科技")
        XCTAssertEqual(card.jobTitle, "工程师")
        XCTAssertEqual(card.mobile, "13800001111")
        XCTAssertNil(card.phone)
        XCTAssertEqual(card.email, "david@example.com")
        XCTAssertNil(card.website)
        XCTAssertNil(card.address)
        XCTAssertEqual(card.tags, ["客户"])
        XCTAssertEqual(card.notes, "老客户")
        XCTAssertEqual(card.createdAt, Date(timeIntervalSinceReferenceDate: 700_000_000))
    }

    /// 旧版单值字段 `mobile` / `email` 解码后迁移为 `phones` / `emails` 数组。
    func testLegacySingleValueFieldsMigrateToArrays() throws {
        let cards = try JSONDecoder().decode([BusinessCard].self, from: try legacyJSONData())
        let card = try XCTUnwrap(cards.first)

        XCTAssertEqual(card.phones, [PhoneEntry(label: .mobile, number: "13800001111")])
        XCTAssertEqual(card.emails, ["david@example.com"])
        XCTAssertEqual(card.primaryPhone, "13800001111")
        XCTAssertEqual(card.mobile, "13800001111")
        XCTAssertEqual(card.email, "david@example.com")
    }

    /// 多值数组编码后再解码，顺序与内容保持不变。
    func testMultiValueArraysRoundTrip() throws {
        let card = BusinessCard(
            name: "王小明",
            phones: [
                PhoneEntry(label: .mobile, number: "13800000001"),
                PhoneEntry(label: .work, number: "021-66668888"),
                PhoneEntry(label: .fax, number: "021-66668899"),
                PhoneEntry(label: .other, number: "400-800-1234")
            ],
            emails: ["wangxm@zhilian.example.cn", "xiaoming.wang@example.com"]
        )

        let data = try JSONEncoder().encode([card])
        let decoded = try XCTUnwrap(try JSONDecoder().decode([BusinessCard].self, from: data).first)

        XCTAssertEqual(decoded.phones.count, 4)
        XCTAssertEqual(decoded.phones.map(\.label), [.mobile, .work, .fax, .other])
        XCTAssertEqual(decoded.phones.map(\.number), card.phones.map(\.number))
        XCTAssertEqual(decoded.emails, card.emails)
        XCTAssertEqual(decoded, card)
    }

    // MARK: - 分别缺失新增字段

    /// 缺少 ocrRawText（recognitionStatus 存在）→ 解码成功，ocrRawText 为 nil。
    func testMissingOcrRawTextDecodesToNil() throws {
        let base = try JSONEncoder().encode([BusinessCard(name: "朱宏明", ocrRawText: "原文", recognitionStatus: .pending)])
        let data = try dataByRemovingKey("ocrRawText", from: base)

        let cards = try JSONDecoder().decode([BusinessCard].self, from: data)

        XCTAssertEqual(cards.first?.name, "朱宏明")
        XCTAssertNil(cards.first?.ocrRawText)
        XCTAssertEqual(cards.first?.recognitionStatus, .pending, "其余字段不受缺失字段影响")
    }

    /// 缺少 recognitionStatus（ocrRawText 存在）→ 解码成功，默认 .recognized。
    /// 默认值依据业务语义：旧版没有“待识别”概念，旧数据均为完整名片，等价于已识别。
    func testMissingRecognitionStatusDefaultsToRecognized() throws {
        let base = try JSONEncoder().encode([BusinessCard(name: "李明", ocrRawText: "原文", recognitionStatus: .pending)])
        let data = try dataByRemovingKey("recognitionStatus", from: base)

        let cards = try JSONDecoder().decode([BusinessCard].self, from: data)

        XCTAssertEqual(cards.first?.name, "李明")
        XCTAssertEqual(cards.first?.ocrRawText, "原文", "ocrRawText 不得因 recognitionStatus 缺失而丢失")
        XCTAssertEqual(cards.first?.recognitionStatus, .recognized)
    }

    /// 旧版完整名片经新版本解码后再编码，旧字段不被篡改。
    func testLegacyCardSurvivesDecodeEncodeCycleUnchanged() throws {
        let legacy = try legacyJSONData()
        let cards = try JSONDecoder().decode([BusinessCard].self, from: legacy)

        let reencoded = try JSONEncoder().encode(cards)
        let decoded = try JSONDecoder().decode([BusinessCard].self, from: reencoded)

        XCTAssertEqual(decoded, cards)
        XCTAssertEqual(decoded.first?.name, "陈大卫")
        XCTAssertEqual(decoded.first?.tags, ["客户"])
    }

    // MARK: - 新版数据往返

    /// 当前版本完整 JSON 编码后再解码，所有字段保持一致（含 pending 状态、多行原文、标签、备注）。
    func testNewFormatRoundTripPreservesAllFields() throws {
        let card = fullyPopulatedCard()

        let data = try JSONEncoder().encode([card])
        let decoded = try JSONDecoder().decode([BusinessCard].self, from: data)

        XCTAssertEqual(decoded, [card])
    }
}
