import Foundation
@testable import camcard_s

/// 统一测试名片数据集 + 人工标注 Ground Truth。
///
/// 覆盖课程要求的维度：中文/英文/双语、多电话、字段缺失、歧义、地址、敬称/头衔、
/// 竖版、复杂版式、空文本等。全部使用虚构信息，不含真实个人数据。
enum CardTestFixtures {

    static let all: [CardTestFixture] = [
        // CN-01 中文标准名片
        CardTestFixture(
            id: "CN-01",
            rawText: """
            朱宏明
            Professor
            Tongji University
            Mobile: 13800001234
            Email: zhuhongming@tongji.edu.cn
            """,
            groundTruth: ContactFields(
                name: "朱宏明", company: "Tongji University", jobTitle: "Professor",
                mobile: "13800001234", email: "zhuhongming@tongji.edu.cn"
            )
        ),

        // EN-01 英文标准名片（含官网）
        CardTestFixture(
            id: "EN-01",
            rawText: """
            David Chen
            Technical Director
            ABC Technologies
            Mobile: +1-415-555-0132
            Email: david.chen@example.com
            www.example.com
            """,
            groundTruth: ContactFields(
                name: "David Chen", company: "ABC Technologies", jobTitle: "Technical Director",
                mobile: "+1-415-555-0132", email: "david.chen@example.com", website: "www.example.com"
            )
        ),

        // BI-01 中英双语名片
        CardTestFixture(
            id: "BI-01",
            rawText: """
            王芳
            项目经理
            上海科技有限公司
            手机：13900001111
            电话：021-66668888
            Email: wangfang@example.com
            """,
            groundTruth: ContactFields(
                name: "王芳", company: "上海科技有限公司", jobTitle: "项目经理",
                mobile: "13900001111", phone: "021-66668888", email: "wangfang@example.com"
            )
        ),

        // CN-02 缺 Website（不得虚构）
        CardTestFixture(
            id: "CN-02",
            rawText: """
            李明
            Sales Manager
            ABC Co., Ltd.
            Tel: 021-88886666
            """,
            groundTruth: ContactFields(
                name: "李明", company: "ABC Co., Ltd.", jobTitle: "Sales Manager",
                phone: "021-88886666"
            )
        ),

        // EN-02 缺 Email
        CardTestFixture(
            id: "EN-02",
            rawText: """
            Emily Wang
            HR Manager
            GlobalSoft Ltd.
            Mobile: +86 135 0000 1234
            """,
            groundTruth: ContactFields(
                name: "Emily Wang", company: "GlobalSoft Ltd.", jobTitle: "HR Manager",
                mobile: "+86 135 0000 1234"
            )
        ),

        // MULTI-01 多电话：Mobile / Tel / Fax（传真丢弃）
        CardTestFixture(
            id: "MULTI-01",
            rawText: """
            Jordan Lee
            Lee Consulting
            Mobile: 13900002222
            Tel: 010-12345678
            Fax: 010-87654321
            """,
            groundTruth: ContactFields(
                name: "Jordan Lee", company: "Lee Consulting",
                mobile: "13900002222", phone: "010-12345678"
            )
        ),

        // AMBIG-01 单字歧义：Apple 不猜名也不猜公司
        CardTestFixture(
            id: "AMBIG-01",
            rawText: """
            Apple
            Mobile: 13900003333
            """,
            groundTruth: ContactFields(mobile: "13900003333")
        ),

        // ADDR-01 中文地址（带标签）
        CardTestFixture(
            id: "ADDR-01",
            rawText: """
            张伟
            技术总监
            北京信息技术有限公司
            地址：北京市海淀区中关村大街1号
            Mobile: 13700004444
            Email: zhangwei@abc.com
            """,
            groundTruth: ContactFields(
                name: "张伟", company: "北京信息技术有限公司", jobTitle: "技术总监",
                mobile: "13700004444", email: "zhangwei@abc.com", address: "北京市海淀区中关村大街1号"
            )
        ),

        // SAME-01 邮箱与网址同行
        CardTestFixture(
            id: "SAME-01",
            rawText: """
            David Chen
            Email: david@abc.com  Website: abc.com
            """,
            groundTruth: ContactFields(
                name: "David Chen", email: "david@abc.com", website: "abc.com"
            )
        ),

        // EMPTY-01 空文本
        CardTestFixture(
            id: "EMPTY-01",
            rawText: "",
            groundTruth: ContactFields()
        ),

        // EMAIL-01 仅邮箱
        CardTestFixture(
            id: "EMAIL-01",
            rawText: "david@example.com",
            groundTruth: ContactFields(email: "david@example.com")
        ),

        // HON-01 敬称 Dr.（剥离敬称，保留姓名）
        CardTestFixture(
            id: "HON-01",
            rawText: """
            Dr. Sarah Johnson
            Cardiologist
            City Hospital
            Mobile: 13000005555
            """,
            groundTruth: ContactFields(
                name: "Sarah Johnson", company: "City Hospital", jobTitle: "Cardiologist",
                mobile: "13000005555"
            )
        ),

        // PROF-01 头衔前缀 Professor（头衔→职位，余下→姓名）
        CardTestFixture(
            id: "PROF-01",
            rawText: """
            Professor Michael Brown
            Department of Physics
            MIT
            Tel: 617-555-0100
            """,
            groundTruth: ContactFields(
                name: "Michael Brown", company: "MIT", jobTitle: "Professor", phone: "617-555-0100"
            )
        ),

        // CN-03 竖版（地址位于顶部）
        CardTestFixture(
            id: "CN-03",
            rawText: """
            上海市浦东新区世纪大道100号
            陈晓东
            高级工程师
            上海网络科技有限公司
            Mobile: 13800006666
            """,
            groundTruth: ContactFields(
                name: "陈晓东", company: "上海网络科技有限公司", jobTitle: "高级工程师",
                mobile: "13800006666", address: "上海市浦东新区世纪大道100号"
            )
        ),

        // TECH-01 公司名与职位含相似词（校验不误判）
        CardTestFixture(
            id: "TECH-01",
            rawText: """
            Kevin Smith
            Technical Director
            TechNova Inc.
            Mobile: +1 202 555 0110
            Email: kevin@technova.com
            """,
            groundTruth: ContactFields(
                name: "Kevin Smith", company: "TechNova Inc.", jobTitle: "Technical Director",
                mobile: "+1 202 555 0110", email: "kevin@technova.com"
            )
        ),

        // CONSULT-01 人名与公司同名（Lee）
        CardTestFixture(
            id: "CONSULT-01",
            rawText: """
            Jordan Lee
            Lee Consulting
            Tel: 021-55557777
            """,
            groundTruth: ContactFields(
                name: "Jordan Lee", company: "Lee Consulting", phone: "021-55557777"
            )
        ),

        // CN-04 手机/电话/传真中文
        CardTestFixture(
            id: "CN-04",
            rawText: """
            刘洋
            市场总监
            深圳蓝海集团
            手机：13600007777
            电话：0755-88889999
            传真：0755-88880000
            """,
            groundTruth: ContactFields(
                name: "刘洋", company: "深圳蓝海集团", jobTitle: "市场总监",
                mobile: "13600007777", phone: "0755-88889999"
            )
        ),

        // EN-03 公司含 Inc.
        CardTestFixture(
            id: "EN-03",
            rawText: """
            Anna Lee
            Product Manager
            BrightPath Inc.
            Mobile: +44 20 7946 0100
            Email: anna@brightpath.com
            """,
            groundTruth: ContactFields(
                name: "Anna Lee", company: "BrightPath Inc.", jobTitle: "Product Manager",
                mobile: "+44 20 7946 0100", email: "anna@brightpath.com"
            )
        ),

        // CN-05 仅姓名与公司
        CardTestFixture(
            id: "CN-05",
            rawText: """
            赵敏
            上海创意设计有限公司
            """,
            groundTruth: ContactFields(name: "赵敏", company: "上海创意设计有限公司")
        ),

        // BI-02 中文姓名 + 英文头衔
        CardTestFixture(
            id: "BI-02",
            rawText: """
            周杰
            Senior Engineer
            杭州科技有限公司
            Tel: 0571-33334444
            """,
            groundTruth: ContactFields(
                name: "周杰", company: "杭州科技有限公司", jobTitle: "Senior Engineer",
                phone: "0571-33334444"
            )
        ),

        // WEBSITE-01 网址带 https
        CardTestFixture(
            id: "WEBSITE-01",
            rawText: """
            David Chen
            Email: david@abc.com
            https://www.abc.com
            """,
            groundTruth: ContactFields(
                name: "David Chen", email: "david@abc.com", website: "https://www.abc.com"
            )
        ),

        // EMAIL-02 Email 带标签
        CardTestFixture(
            id: "EMAIL-02",
            rawText: """
            Linda Green
            Email: linda.green@mail.co.uk
            """,
            groundTruth: ContactFields(name: "Linda Green", email: "linda.green@mail.co.uk")
        ),

        // PHONE-01 无标签纯数字：不得按出现顺序猜手机/办公电话（审核 张-R3-03），统一记为“其他”
        CardTestFixture(
            id: "PHONE-01",
            rawText: """
            Mark Wilson
            13800008888
            021-88886666
            """,
            groundTruth: ContactFields(
                name: "Mark Wilson",
                phones: [
                    PhoneEntry(label: .other, number: "13800008888"),
                    PhoneEntry(label: .other, number: "021-88886666")
                ]
            )
        ),

        // CN-06 地址含邮编
        CardTestFixture(
            id: "CN-06",
            rawText: """
            黄丽
            财务总监
            广州南方集团有限公司
            地址：广州市天河区天河路100号 邮编510000
            Tel: 020-66667777
            """,
            groundTruth: ContactFields(
                name: "黄丽", company: "广州南方集团有限公司", jobTitle: "财务总监",
                phone: "020-66667777", address: "广州市天河区天河路100号 邮编510000"
            )
        ),

        // EN-04 姓名在职位之后
        CardTestFixture(
            id: "EN-04",
            rawText: """
            Software Architect
            Robert Miller
            BlueWave Ltd.
            Mobile: +1 415 555 0120
            """,
            groundTruth: ContactFields(
                name: "Robert Miller", company: "BlueWave Ltd.", jobTitle: "Software Architect",
                mobile: "+1 415 555 0120"
            )
        ),

        // MULTI-02 多 Email（取首个）
        CardTestFixture(
            id: "MULTI-02",
            rawText: """
            David Chen
            Email: david.chen@example.com
            Email: dchen@gmail.com
            """,
            groundTruth: ContactFields(name: "David Chen", email: "david.chen@example.com")
        ),

        // CN-07 仅姓名（多字段缺失）
        CardTestFixture(
            id: "CN-07",
            rawText: "李华",
            groundTruth: ContactFields(name: "李华")
        ),

        // ADDR-02 英文地址（address 标签）
        CardTestFixture(
            id: "ADDR-02",
            rawText: """
            Tom Baker
            Address: 221B Baker Street, London
            Mobile: +44 7700 900123
            """,
            groundTruth: ContactFields(
                name: "Tom Baker", mobile: "+44 7700 900123", address: "221B Baker Street, London"
            )
        ),

        // EN-05 全字段缺失（仅装饰性文字）
        CardTestFixture(
            id: "EN-05",
            rawText: "Business Card",
            groundTruth: ContactFields()
        ),

        // MULTI-03 双电话无传真
        CardTestFixture(
            id: "MULTI-03",
            rawText: """
            孙悦
            运营经理
            南京数据有限公司
            手机：13300009999
            座机：025-77776666
            """,
            groundTruth: ContactFields(
                name: "孙悦", company: "南京数据有限公司", jobTitle: "运营经理",
                mobile: "13300009999", phone: "025-77776666"
            )
        )
    ]
}