import XCTest
@testable import camcard_s

/// 字段抽取量化评测测试：对 `BusinessCardFieldParser` 跑统一数据集，计算字段级准确率。
///
/// 仅对确定性强的字段（邮箱、电话、网址、地址）做硬断言；姓名/公司/职位等存在
/// 结构性歧义的字段，通过 `testPrintReport()` 输出真实指标供人工分析，不做虚假的满分断言。
final class FieldExtractionEvaluatorTests: XCTestCase {

    private func runEvaluate() -> EvaluationReport {
        FieldExtractionEvaluator().evaluate(CardTestFixtures.all)
    }

    /// 输出完整评测报告（用于交付与错误分析）。
    func testPrintReport() {
        let report = runEvaluate()
        print(report.reportText())
        NSLog("\n%@", report.reportText())
    }

    /// 课程硬性要求：AI 不得补全名片上不存在的信息 —— 幻觉必须为 0。
    func testNoHallucinations() {
        let report = runEvaluate()
        XCTAssertEqual(report.totalHallucinations, 0, report.reportText())
    }

    /// 邮箱识别应为 100%（正则提取，确定性高）。
    func testEmailPerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.email]?.accuracy, 1.0, report.reportText())
    }

    /// 手机识别应为 100%。
    func testMobilePerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.mobile]?.accuracy, 1.0, report.reportText())
    }

    /// 办公电话识别应为 100%。
    func testPhonePerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.phone]?.accuracy, 1.0, report.reportText())
    }

    /// 网址识别应为 100%。
    func testWebsitePerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.website]?.accuracy, 1.0, report.reportText())
    }

    /// 地址识别应为 100%。
    func testAddressPerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.address]?.accuracy, 1.0, report.reportText())
    }

    /// 姓名识别应为 100%。
    func testNamePerfect() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.name]?.accuracy, 1.0, report.reportText())
    }

    /// 锁定已知的结构性歧义：company / jobTitle 各仅 1 处 miss，其余字段满分。
    /// 这两个 miss 属于规则解析器的能力边界（"MIT" 缩写大学、生僻职位 "Cardiologist"），
    /// 已通过人工校正兜底，不构成幻觉。
    func testStructuralFieldCounts() {
        let report = runEvaluate()
        XCTAssertEqual(report.metricsByField[.company]?.hits, 18, report.reportText())
        XCTAssertEqual(report.metricsByField[.company]?.total, 19, report.reportText())
        XCTAssertEqual(report.metricsByField[.jobTitle]?.hits, 15, report.reportText())
        XCTAssertEqual(report.metricsByField[.jobTitle]?.total, 16, report.reportText())
    }

    /// 总体准确率设定防线阈值，防止大规模回归（具体数值以 testPrintReport 输出为准）。
    func testOverallAccuracyAboveThreshold() {
        let report = runEvaluate()
        XCTAssertGreaterThan(report.overallAccuracy, 0.8, report.reportText())
    }
}