import XCTest
@testable import camcard_s

/// `ContactExporter` 的 vCard 生成测试（对应 T19 字段映射）。
final class ContactExporterTests: XCTestCase {

    /// 完整名片：各字段映射为对应 vCard 行。
    func testVCardContainsFields() {
        let card = BusinessCard(
            name: "David Chen",
            company: "ABC Technologies",
            jobTitle: "Technical Director",
            mobile: "+1-415-555-0132",
            phone: "+1-415-555-0100",
            email: "david.chen@example.com",
            website: "www.example.com",
            address: "1 Market St, SF"
        )
        let vcard = ContactExporter.vCard(from: card)

        XCTAssertTrue(vcard.contains("BEGIN:VCARD"))
        XCTAssertTrue(vcard.contains("VERSION:3.0"))
        XCTAssertTrue(vcard.contains("FN:David Chen"))
        XCTAssertTrue(vcard.contains("ORG:ABC Technologies"))
        XCTAssertTrue(vcard.contains("TITLE:Technical Director"))
        XCTAssertTrue(vcard.contains("TEL;TYPE=CELL:+1-415-555-0132"))
        XCTAssertTrue(vcard.contains("TEL;TYPE=WORK:+1-415-555-0100"))
        XCTAssertTrue(vcard.contains("EMAIL:david.chen@example.com"))
        XCTAssertTrue(vcard.contains("URL:www.example.com"))
        XCTAssertTrue(vcard.contains("ADR;TYPE=WORK:;;1 Market St\\, SF;;;;"))
        XCTAssertTrue(vcard.contains("END:VCARD"))
    }

    /// 空字段不生成对应行（不补全）。
    func testVCardSkipsEmptyFields() {
        let card = BusinessCard(name: "李明")
        let vcard = ContactExporter.vCard(from: card)

        XCTAssertTrue(vcard.contains("FN:李明"))
        XCTAssertFalse(vcard.contains("ORG:"))
        XCTAssertFalse(vcard.contains("EMAIL:"))
        XCTAssertFalse(vcard.contains("TEL;"))
        XCTAssertFalse(vcard.contains("URL:"))
    }

    /// 姓名缺失时仍输出 FN 行（vCard 要求），不崩溃。
    func testVCardWithoutName() {
        let vcard = ContactExporter.vCard(from: BusinessCard(company: "某公司"))
        XCTAssertTrue(vcard.contains("FN:"))
        XCTAssertTrue(vcard.contains("ORG:某公司"))
    }

    /// 地址中的逗号与分号被正确转义。
    func testVCardAddressEscapesSeparators() {
        let card = BusinessCard(address: "A, B; C")
        let vcard = ContactExporter.vCard(from: card)
        XCTAssertTrue(vcard.contains("A\\, B\\; C"))
    }
}