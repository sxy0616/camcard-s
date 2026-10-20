import Foundation

/// 参与量化评测的联系人字段。
enum ContactField: String, CaseIterable {
    case name
    case company
    case jobTitle
    case mobile
    case phone
    case email
    case website
    case address
}

extension ContactFields {
    /// 按字段类型取值，供评测器统一遍历八个字段。
    func value(for field: ContactField) -> String? {
        switch field {
        case .name: return name
        case .company: return company
        case .jobTitle: return jobTitle
        case .mobile: return mobile
        case .phone: return phone
        case .email: return email
        case .website: return website
        case .address: return address
        }
    }
}

/// 单字段评测指标。
struct FieldMetrics {
    var hits = 0
    var misses = 0
    var hallucinations = 0

    /// 该字段在 Ground Truth 中出现（有值）的次数，即准确率的分母。
    var total: Int { hits + misses }

    /// 字段级准确率。该字段在数据集中没有出现时返回 `nil`（不参与计分）。
    var accuracy: Double? {
        total == 0 ? nil : Double(hits) / Double(total)
    }
}

/// 一条错误 / 幻觉样例，用于错误原因分析。
struct FailureDetail {
    let fixtureID: String
    let field: ContactField
    let expected: String?
    let actual: String?
}

/// 整个数据集的评测报告。
struct EvaluationReport {
    let totalCards: Int
    let metricsByField: [ContactField: FieldMetrics]
    let failures: [FailureDetail]

    /// 幻觉总数（Ground Truth 为空却被补全的次数）。课程硬性要求应为 0。
    var totalHallucinations: Int {
        metricsByField.values.reduce(0) { $0 + $1.hallucinations }
    }

    /// 全字段总体准确率（所有字段的命中 / 应有）。
    var overallAccuracy: Double {
        var hits = 0
        var total = 0
        for metrics in metricsByField.values {
            hits += metrics.hits
            total += metrics.total
        }
        return total == 0 ? 1.0 : Double(hits) / Double(total)
    }

    /// 生成可读报告文本，便于交付与归档。
    func reportText() -> String {
        var lines: [String] = []
        lines.append("===== 字段抽取评测报告 =====")
        lines.append("名片总数：\(totalCards)")
        lines.append(String(format: "总体准确率：%.1f%%", overallAccuracy * 100))
        lines.append("幻觉（补全不存在信息）：\(totalHallucinations) 处")
        lines.append("")
        lines.append("各字段准确率：")
        for field in ContactField.allCases {
            let metrics = metricsByField[field] ?? FieldMetrics()
            let acc = metrics.accuracy.map { String(format: "%.1f%%", $0 * 100) } ?? "—（无该字段）"
            lines.append("  \(field.rawValue.padding(toLength: 9, withPad: " ", startingAt: 0)) 命中 \(metrics.hits)/\(metrics.total)  \(acc)  幻觉 \(metrics.hallucinations)")
        }
        if !failures.isEmpty {
            lines.append("")
            lines.append("错误样例（\(failures.count) 条）：")
            for failure in failures {
                let expected = failure.expected.map { "\"\($0)\"" } ?? "（空）"
                let actual = failure.actual.map { "\"\($0)\"" } ?? "（空）"
                lines.append("  [\(failure.fixtureID)] \(failure.field.rawValue): 期望 \(expected) vs 实际 \(actual)")
            }
        }
        return lines.joined(separator: "\n")
    }
}

/// 一条测试名片：OCR 原始文本 + 人工标注的 Ground Truth。
struct CardTestFixture {
    let id: String
    /// OCR 拼接后的原始文本。
    let rawText: String
    /// 人工标注的期望结构化字段。
    let groundTruth: ContactFields
}

/// 字段抽取评测器：对 `BusinessCardFieldParser` 的输出与 Ground Truth 做字段级对比。
///
/// 判定规则（逐字段）：
/// - 命中：GT 有值，解析值非空且归一化后相等。
/// - 遗漏：GT 有值，解析值为空或不相等。
/// - 幻觉：GT 无值，解析值却非空 —— 视为"补全了名片上不存在的信息"。
/// - 双方皆空：不参与计分。
struct FieldExtractionEvaluator {

    let parser: BusinessCardFieldParser

    init(parser: BusinessCardFieldParser = BusinessCardFieldParser()) {
        self.parser = parser
    }

    func evaluate(_ fixtures: [CardTestFixture]) -> EvaluationReport {
        var metrics: [ContactField: FieldMetrics] = [:]
        for field in ContactField.allCases {
            metrics[field] = FieldMetrics()
        }
        var failures: [FailureDetail] = []

        for fixture in fixtures {
            let predicted = parser.parse(fixture.rawText)
            for field in ContactField.allCases {
                let expected = fixture.groundTruth.value(for: field)
                let actual = predicted.value(for: field)
                switch outcome(expected: expected, actual: actual, field: field) {
                case .hit:
                    metrics[field]!.hits += 1
                case .miss:
                    metrics[field]!.misses += 1
                    failures.append(FailureDetail(fixtureID: fixture.id, field: field, expected: expected, actual: actual))
                case .hallucination:
                    metrics[field]!.hallucinations += 1
                    failures.append(FailureDetail(fixtureID: fixture.id, field: field, expected: expected, actual: actual))
                case .neither:
                    break
                }
            }
        }

        return EvaluationReport(totalCards: fixtures.count, metricsByField: metrics, failures: failures)
    }

    // MARK: - 判定与归一化

    private enum Outcome {
        case hit, miss, hallucination, neither
    }

    private func outcome(expected: String?, actual: String?, field: ContactField) -> Outcome {
        switch (expected, actual) {
        case (nil, nil):
            return .neither
        case (let expected?, nil):
            return .miss
        case (nil, let actual?):
            return .hallucination
        case (let expected?, let actual?):
            return normalize(expected, field: field) == normalize(actual, field: field) ? .hit : .miss
        }
    }

    /// 归一化：让无关的大小写、空白、格式差异不影响判定，但保留内容本身的差异（错字仍判错）。
    private func normalize(_ value: String, field: ContactField) -> String {
        switch field {
        case .mobile, .phone:
            // 电话号码只按数字与区号 `+` 比较，忽略空格、括号、连字符。
            return value.filter { $0.isNumber || $0 == "+" }
        case .email:
            return value.trimmingCharacters(in: .whitespaces).lowercased()
        default:
            return value
                .lowercased()
                .split(separator: " ")
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespaces)
        }
    }
}