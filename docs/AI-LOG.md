# AI 日志（AI-LOG）

> 记录本项目使用 **TRAE** 进行 SDD 增量开发的真实过程、AI Context Control 实践，
> 以及 OCR / 字段抽取等**概率性 AI 功能**的能力边界分析。
> 对应课程第 16 章（禁止“一个 Prompt 生成整个 App”）与第 18 章 Week 6（AI 协作记录 / 能力边界分析）。

## 1. 协作原则

- **增量交付**：每次只让 AI 完成一个可测试的切片（模型 / 服务 / 页面 / 测试），绝不整体生成。
- **接口冻结**：修改前明确“不得改动”的模块（如 `OCRService`、`BusinessCard`、既有已通过测试）。
- **回归保护**：每次改动后编译并运行全部既有测试，新增测试与既有测试同时保留。
- **人工验证优先**：AI 生成的代码不天然正确，必须经 构建 + 测试 + 人工核对 后才纳入版本。
- **验收与修复分离**：验收阶段只记录问题、不改代码；问题按严重度分级后再分批修复。

## 2. 协作日志（按轮次）

| 轮次 | 目标 | AI 产出 | 验证 |
|------|------|---------|------|
| W1 | Specification / 黑盒观察 | 页面清单、状态清单、数据 Schema、测试名片集、Reference Test Suite | 人工评审 spec |
| W2 | 架构 + UI + 数据模型 | `BusinessCard`、`CardStore`、`CardListView`、空状态、首批单元测试 | XCTest |
| W3 | Camera + OCR | 相机/相册权限流程、`OCRService`、OCR 原始结果、OCR 测试 | XCTest + 真机 |
| W4 | 结构化抽取 + 人工校正 | `BusinessCardFieldParser`、`CardCorrectionView`、字段映射测试 | XCTest + 测试名片集 |
| W5 | 管理 + 持久化 + 导出 | 搜索/标签/备注/编辑/删除、JSON 持久化、vCard 导出 | XCTest |
| W6 | 验收 + 回归 + 修复 | 量化评测、数据恢复写保护、Reference Test Suite 映射 | XCTest + 审计 |
| 修复 P0/P1 | 区域检测校正 / 详情看图 / 相册权限 | `CardDetectionService`、`CardDetectionView`、`PhotoPickerView`、`ZoomableImageView` | XCTest + 构建 |
| 修复 P2 | 方向校正 / 标签全局删除 | `ImageNormalizer`、`ScanFlowModel` 归一化、`CardListView` 长按删除标签 | XCTest + 构建 |
| 修复 P3 | 文档 / 测试补全 | `spec.md`、`README`、`AI-LOG.md`、`error-analysis.md`、`CardDetectionServiceTests` | build-for-testing |

> 关键约束（来自验收阶段）：不修改生产/测试代码、不删除或弱化断言、不虚构测试结果、
> 不把未执行或环境受限的测试报告为通过。

## 3. AI Context Control 实践

| 实践 | 具体做法 |
|------|----------|
| 明确“不修改”边界 | 修改字段解析时，冻结 `BusinessCard` / `OCRService` / 既有通过测试 |
| 单切片提示 | “现有 OCR 已返回原始文本，仅实现字段映射，未知字段返回 nil，不得虚构” |
| 精准回归 | “TC07 公司被识别为姓名，只改字段分类规则，不改模型，改后全量回归” |
| 报告真实结果 | 环境受限时明确标注“未验证”，不用估算值冒充通过 |

## 4. AI 能力边界分析（概率性功能）

### 4.1 字段歧义
- 例：`Apple` 可能是公司、产品或地址。
- 边界：只在有明确标签（`Company:` / `www.`）或位置强特征时归类，否则保守留空。
- 结论：歧义不应由 AI“猜”，应暴露给人工校正。

### 4.2 人名与公司混淆
- 例：`Jordan Lee` / `Lee Consulting`。
- 边界：首行常为姓名，但双语/竖版版式破坏该假设；无法区分时宁可只填姓名并保留原文。

### 4.3 多电话号码
- 例：同时存在 Mobile / Office / Fax。
- 边界：依赖 `Mobile:` / `Tel:` / `Fax:` 前缀区分；无前缀时无法可靠区分 Office 与 Fax，不虚构类型。

### 4.4 中英文混排
- 例：`朱宏明` / `Professor` / `Tongji University`。
- 边界：公司/职位判断依赖语言特征与行序，易错；保留 OCR 原文便于字段级归因。

### 4.5 字段缺失（最重要）
- 例：名片无 Website。
- 边界：**AI 不得凭空生成 Website**；无法确认时返回 `nil`。
- 结论：信息抽取中“合理猜测”可能恰是软件错误；缺失即缺失。

## 5. 量化评价

- 固定测试名片集 + Ground Truth（`camcard-sTests/CardTestFixtures.swift`），
  由 `FieldExtractionEvaluator` 计算字段级准确率。
- 确定性功能（UI/导航/状态/持久化/搜索/标签/导出）以 Reference Test Suite 100% 通过为目标；
  概率性功能（OCR/字段抽取）以“可量化准确率 + 可人工校正 + 不虚构缺失字段”为验收标准。

## 6. 结论

- AI 是加速器，不是正确性来源；规格与测试才是最终依据。
- 概率性模块必须保留原始输出、允许人工校正、拒绝虚构；确定性模块必须由测试回归保护。
