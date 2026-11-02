import XCTest
import Contacts
@testable import camcard_s

/// `ContactExporter` 的 vCard 转义测试。
///
/// 覆盖 RFC 2426 要求转义的字符：反斜杠、换行、逗号、分号；
/// 并用系统 Contacts 框架的真实验析器做结构回读验证（`CNContactVCardSerialization` 仅解析文本，
/// 不访问通讯录数据库，无需权限）。
final class ContactExporterEscapingTests: XCTestCase {

    // MARK: - 单行转义断言

    /// 姓名包含逗号：FN 与 N 中的逗号必须转义。
    func testNameWithCommaIsEscaped() {
        let vcard = ContactExporter.vCard(from: BusinessCard(name: "Doe, Jane"))

        XCTAssertTrue(vcard.contains("FN:Doe\\, Jane"))
        XCTAssertTrue(vcard.contains("N:Doe\\, Jane"))
    }

    /// 姓名包含分号：不转义会被解析为 N 的组件分隔符。
    func testNameWithSemicolonIsEscaped() {
        let vcard = ContactExporter.vCard(from: BusinessCard(name: "Lee; Smith"))

        XCTAssertTrue(vcard.contains("FN:Lee\\; Smith"))
        XCTAssertTrue(vcard.contains("N:Lee\\; Smith"))
    }

    /// 公司名包含逗号与分号：ORG 内部文本的分隔符必须转义，不得产生额外结构组件。
    func testCompanyWithCommaAndSemicolonIsEscaped() {
        let vcard = ContactExporter.vCard(from: BusinessCard(company: "Lee; Smith & Co, Ltd"))

        XCTAssertTrue(vcard.contains("ORG:Lee\\; Smith & Co\\, Ltd"))
    }

    /// 职位包含特殊字符。
    func testJobTitleWithSpecialCharactersIsEscaped() {
        let vcard = ContactExporter.vCard(from: BusinessCard(jobTitle: "R&D, 总监; 首席"))

        XCTAssertTrue(vcard.contains("TITLE:R&D\\, 总监\\; 首席"))
    }

    /// 地址包含逗号、分号与换行：ADR 组件内全部转义，换行转义为字面 `\n`。
    func testAddressWithCommaSemicolonNewlineIsEscaped() {
        let card = BusinessCard(address: "1 Market St, SF; Floor 3\nSuite 5")
        let vcard = ContactExporter.vCard(from: card)

        XCTAssertTrue(
            vcard.contains("ADR;TYPE=WORK:;;1 Market St\\, SF\\; Floor 3\\nSuite 5;;;;")
        )
        // 不应存在未转义的结构破坏：ADR 行仍是单行。
        let adrLines = vcard.components(separatedBy: "\r\n").filter { $0.hasPrefix("ADR") }
        XCTAssertEqual(adrLines.count, 1, "地址中的换行必须转义，不得拆出多行")
    }

    /// 反斜杠必须先于其他字符转义（双写），避免产生非法转义序列。
    func testBackslashIsEscaped() {
        let vcard = ContactExporter.vCard(from: BusinessCard(company: "A\\B Corp"))

        XCTAssertTrue(vcard.contains("ORG:A\\\\B Corp"))
    }

    // MARK: - 不退化

    /// 空字段仍按原设计跳过，不生成对应行。
    func testEmptyFieldsStillOmitted() {
        let vcard = ContactExporter.vCard(from: BusinessCard(name: "李明"))

        XCTAssertTrue(vcard.contains("FN:李明"))
        XCTAssertFalse(vcard.contains("ORG:"))
        XCTAssertFalse(vcard.contains("TITLE:"))
        XCTAssertFalse(vcard.contains("TEL;"))
        XCTAssertFalse(vcard.contains("EMAIL:"))
        XCTAssertFalse(vcard.contains("URL:"))
    }

    /// 普通中文/英文联系人导出不受转义改动影响（无特殊字符时输出与改动前一致）。
    func testNormalChineseAndEnglishExportUnchanged() {
        let card = BusinessCard(
            name: "朱宏明",
            company: "同济大学",
            jobTitle: "教授",
            mobile: "13800001234",
            phone: "021-65980000",
            email: "zhuhongming@tongji.edu.cn",
            website: "www.tongji.edu.cn",
            address: "上海市杨浦区四平路1239号"
        )
        let vcard = ContactExporter.vCard(from: card)

        XCTAssertTrue(vcard.contains("FN:朱宏明"))
        XCTAssertTrue(vcard.contains("N:朱宏明"))
        XCTAssertTrue(vcard.contains("ORG:同济大学"))
        XCTAssertTrue(vcard.contains("TITLE:教授"))
        XCTAssertTrue(vcard.contains("TEL;TYPE=CELL:13800001234"))
        XCTAssertTrue(vcard.contains("TEL;TYPE=WORK:021-65980000"))
        XCTAssertTrue(vcard.contains("EMAIL:zhuhongming@tongji.edu.cn"))
        XCTAssertTrue(vcard.contains("URL:www.tongji.edu.cn"))
        XCTAssertTrue(vcard.contains("ADR;TYPE=WORK:;;上海市杨浦区四平路1239号;;;;"))
    }

    // MARK: - 真实验析器回读

    /// 用系统 Contacts 框架解析导出结果：结构不应被特殊字符破坏，
    /// 字段值转义后应可无损还原。
    func testSpecialCharactersRoundTripWithContactsFramework() throws {
        let card = BusinessCard(
            name: "Doe, Jane",
            company: "Lee; Smith & Co",
            jobTitle: "R&D, 经理"
        )
        let data = Data(ContactExporter.vCard(from: card).utf8)

        let contacts = try CNContactVCardSerialization.contactsWithData(data)

        XCTAssertEqual(contacts.count, 1)
        let contact = try XCTUnwrap(contacts.first)
        XCTAssertEqual(contact.organizationName, "Lee; Smith & Co")
        XCTAssertEqual(contact.jobTitle, "R&D, 经理")
    }
}
