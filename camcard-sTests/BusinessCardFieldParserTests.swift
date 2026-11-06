import XCTest
@testable import camcard_s

/// `BusinessCardFieldParser` 的字段解析测试。
///
/// 每个用例都给出名片文本与**人工标注的 Ground Truth**（期望结果），
/// 未出现的字段一律期望 `nil` —— 解析器不得臆造名片上不存在的信息。
final class BusinessCardFieldParserTests: XCTestCase {

    private let parser = BusinessCardFieldParser()

    /// TC01 中文名片：姓名 / 职位 / 公司 / 手机 / 邮箱。
    func testChineseCard() {
        let raw = """
        朱宏明
        Professor
        Tongji University
        Mobile: 13800001234
        Email: zhuhongming@tongji.edu.cn
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "朱宏明",
                company: "Tongji University",
                jobTitle: "Professor",
                mobile: "13800001234",
                email: "zhuhongming@tongji.edu.cn"
            )
        )
    }

    /// TC02 英文名片：含手机、邮箱与官网。
    func testEnglishCardWithWebsite() {
        let raw = """
        David Chen
        Technical Director
        ABC Technologies
        Mobile: +1-415-555-0132
        Email: david.chen@example.com
        www.example.com
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "David Chen",
                company: "ABC Technologies",
                jobTitle: "Technical Director",
                mobile: "+1-415-555-0132",
                email: "david.chen@example.com",
                website: "www.example.com"
            )
        )
    }

    /// TC03 字段缺失：名片没有官网，解析器不得虚构 website。
    func testMissingWebsiteIsNotFabricated() {
        let raw = """
        李明
        Sales Manager
        ABC Co., Ltd.
        Tel: 021-88886666
        """

        let fields = parser.parse(raw)
        XCTAssertEqual(fields.name, "李明")
        XCTAssertEqual(fields.jobTitle, "Sales Manager")
        XCTAssertEqual(fields.company, "ABC Co., Ltd.")
        XCTAssertEqual(fields.phone, "021-88886666")
        XCTAssertNil(fields.website, "名片未提供官网时必须返回 nil，不得虚构")
        XCTAssertNil(fields.mobile)
        XCTAssertNil(fields.email)
        XCTAssertNil(fields.address)
    }

    /// TC04 中英混排：中文姓名 / 职位 / 公司，手机与办公电话分别归类。
    func testBilingualCardPhoneClassification() {
        let raw = """
        王芳
        项目经理
        上海科技有限公司
        手机：13900001111
        电话：021-66668888
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "王芳",
                company: "上海科技有限公司",
                jobTitle: "项目经理",
                mobile: "13900001111",
                phone: "021-66668888"
            )
        )
    }

    /// TC05 多电话：Mobile / Tel / Fax 同时存在，传真号因无对应字段而丢弃（不误填）。
    func testMultiplePhonesMobileOfficeFax() {
        let raw = """
        Jordan Lee
        Lee Consulting
        Mobile: 13900002222
        Tel: 010-12345678
        Fax: 010-87654321
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "Jordan Lee",
                company: "Lee Consulting",
                mobile: "13900002222",
                phone: "010-12345678"
            )
        )
    }

    /// TC06 字段歧义：单一单词（如 Apple）既可能是公司也可能是产品，无法确认时不得猜成人名。
    func testAmbiguousSingleWordIsNotGuessedAsName() {
        let raw = """
        Apple
        Mobile: 13900003333
        """

        let fields = parser.parse(raw)
        XCTAssertEqual(fields.mobile, "13900003333")
        XCTAssertNil(fields.name, "无法确认的单词不得臆造为姓名")
        XCTAssertNil(fields.company)
    }

    /// TC07 含地址：带“地址：”标签的地址应被识别并剥离标签。
    func testAddressWithLabel() {
        let raw = """
        张伟
        技术总监
        北京信息技术有限公司
        地址：北京市海淀区中关村大街1号
        Mobile: 13700004444
        Email: zhangwei@abc.com
        """

        let fields = parser.parse(raw)
        XCTAssertEqual(fields.name, "张伟")
        XCTAssertEqual(fields.jobTitle, "技术总监")
        XCTAssertEqual(fields.company, "北京信息技术有限公司")
        XCTAssertEqual(fields.address, "北京市海淀区中关村大街1号")
        XCTAssertEqual(fields.mobile, "13700004444")
        XCTAssertEqual(fields.email, "zhangwei@abc.com")
        XCTAssertNil(fields.phone)
        XCTAssertNil(fields.website)
    }

    /// TC08 只有邮箱：其余字段全部为空，不得补全。
    func testEmailOnly() {
        let raw = """
        david@example.com
        """

        XCTAssertEqual(parser.parse(raw), ContactFields(email: "david@example.com"))
    }

    /// TC09 邮箱与网址在同一行：应各自正确分离，不能把邮箱误当网址。
    func testEmailAndWebsiteOnSameLine() {
        let raw = """
        David Chen
        Email: david@abc.com  Website: abc.com
        """

        let fields = parser.parse(raw)
        XCTAssertEqual(fields.name, "David Chen")
        XCTAssertEqual(fields.email, "david@abc.com")
        XCTAssertEqual(fields.website, "abc.com")
    }

    /// TC10 空文本：所有字段均为空，且不崩溃。
    func testEmptyTextProducesAllNil() {
        XCTAssertEqual(parser.parse(""), ContactFields())
    }

    /// TC11 缩写机构/大学：全大写缩写（如 MIT）应识别为机构/公司，而非人名。
    func testAcronymOrganization() {
        let raw = """
        Professor Michael Brown
        Department of Physics
        MIT
        Tel: 617-555-0100
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "Michael Brown",
                company: "MIT",
                jobTitle: "Professor",
                phone: "617-555-0100"
            )
        )
    }

    /// TC12 生僻职位：不在原关键词表中的英文职位（如 Cardiologist）应被识别为职位。
    func testUncommonJobTitle() {
        let raw = """
        Dr. Sarah Johnson
        Cardiologist
        City Hospital
        Mobile: 13000005555
        """

        XCTAssertEqual(
            parser.parse(raw),
            ContactFields(
                name: "Sarah Johnson",
                company: "City Hospital",
                jobTitle: "Cardiologist",
                mobile: "13000005555"
            )
        )
    }
}
