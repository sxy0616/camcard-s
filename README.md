# CamCardReplica — 名片全能王功能切片复刻

> 《移动应用开发》课程作业：基于 **SDD（Specification-Driven Development）+ TRAE** 的
> “名片全能王（CamCard）”功能切片 100% 黑盒复刻（iOS + SwiftUI）。

本仓库实现课程第 3 章要求的**“名片数字化与联系人管理”完整闭环**：

```
名片夹 → 拍摄/导入 → 名片区域检测 → 透视/方向校正 → OCR
      → 联系人字段结构化 → 人工校正 → 保存 → 搜索/标签/详情 → 联系人导出
```

## 功能概览

| 功能 | 说明 |
|------|------|
| 名片夹首页 | 列表、首次启动空状态、扫描入口、删除、新增后实时刷新 |
| 拍摄 / 导入 | 相机、相册导入；相机与相册权限的允许 / 拒绝 / 受限分支 |
| 区域检测与校正 | Vision 自动检测名片四边形边界、叠画可视化、四点手动微调、透视校正、EXIF 方向校正 |
| OCR | Vision 端上文字识别（中英），保留原始文本 |
| 字段结构化 | 规则解析为姓名 / 公司 / 职位 / 手机 / 办公电话 / Email / 网站 / 地址 |
| 人工校正 | Human-in-the-Loop 字段确认与修改，空字段不补全 |
| 详情与编辑 | 字段展示、原始/校正图缩放查看、拨号 / 邮件 / 网站跳转、编辑、删除 |
| 搜索 / 标签 / 备注 | 按姓名/公司/职位/电话/Email 搜索；标签筛选、全局删除；备注编辑 |
| 本地持久化 | JSON + 本地图片；数据读取失败写保护 + 备份恢复 |
| 联系人导出 | vCard 3.0（ShareLink 分享） |

## 技术栈

- Swift / SwiftUI，iOS 27.0 部署目标，Xcode 27.0
- Apple **Vision**（`VNRecognizeTextRequest` OCR、`VNDetectRectanglesRequest` 边界检测）
- **Core Image**（`CIPerspectiveCorrection` 四点透视校正）
- PhotosUI / Photos / AVFoundation（相册、相机、权限）
- `@Observable`（Observation 框架）MVVM 状态管理
- JSON 持久化（Codable）+ XCTest 单元测试

## 目录结构

```
camcard-s/
├── MyApp.swift / ContentView.swift      # 入口与根导航
├── Models/
│   ├── BusinessCard.swift               # 名片数据模型（含 Codable 向后兼容）
│   ├── ScanFlowModel.swift              # 扫描流程状态机
│   └── ImageAcquisitionError.swift
├── Views/
│   ├── CardListView.swift               # 名片夹首页
│   ├── ScanEntryView.swift              # 扫描入口
│   ├── CameraCaptureView.swift          # 相机 + 权限
│   ├── PhotoPickerView.swift            # 相册 + 权限
│   ├── CardImagePreviewView.swift       # 预览确认
│   ├── CardDetectionView.swift          # 边界检测 + 四点拖拽
│   ├── OCRRecognizeView.swift           # OCR 识别
│   ├── CardCorrectionView.swift         # 人工校正
│   ├── CardDetailView.swift             # 详情
│   ├── CardEditView.swift               # 编辑
│   ├── ZoomableImageView.swift          # 缩放查看
│   └── CardRowView.swift                # 列表行
├── Services/
│   ├── OCRService.swift                 # Vision OCR
│   ├── CardDetectionService.swift       # 边界检测 + 透视校正
│   ├── ImageNormalizer.swift            # EXIF 方向校正
│   ├── BusinessCardFieldParser.swift    # 规则字段解析
│   ├── FieldExtractionEvaluator.swift   # 字段级准确率评测
│   └── ContactExporter.swift            # vCard 导出
├── Data/
│   ├── CardStore.swift                  # 数据层（增删改查/标签/持久化/写保护）
│   └── CardImageStore.swift             # 图片存取
└── Preview/PreviewSamples.swift         # 预览/测试样本
camcard-sTests/                          # XCTest 单元测试
docs/                                    # SDD 交付文档
```

## 构建与运行

```bash
# 构建应用
xcodebuild -project camcard-s.xcodeproj -scheme camcard-s \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' \
  build OTHER_SWIFT_FLAGS="-disable-sandbox"

# 编译测试目标（不执行）
xcodebuild -project camcard-s.xcodeproj -scheme camcard-s \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' \
  build-for-testing OTHER_SWIFT_FLAGS="-disable-sandbox"

# 执行测试
xcodebuild -project camcard-s.xcodeproj -scheme camcard-s \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' \
  test OTHER_SWIFT_FLAGS="-disable-sandbox"
```

> **环境说明（仅命令行）**：在受沙箱限制的终端中，Swift 编译器默认用 `sandbox-exec` 包裹
> `swift-plugin-server`，会导致宏（`@Observable` / `@State` / `@Preview`）展开失败
> （`Operation not permitted`）。加 `OTHER_SWIFT_FLAGS="-disable-sandbox"` 可绕过。
> 直接用 Xcode GUI 构建不受影响，无需该参数。

## 测试

`camcard-sTests` 覆盖：
- 数据模型编解码与旧数据兼容（`BusinessCardCodableTests`）
- 数据层增删改查、搜索、标签、持久化、数据恢复写保护
  （`CardStoreTests` / `CardStoreTagsTests` / `CardStorePersistenceTests` / `CardStoreDataProtectionTests`）
- 扫描状态机、方向归一化（`ScanFlowModelTests`）
- 边界检测坐标换算与校验（`CardDetectionServiceTests`，对应 T06）
- OCR 阅读顺序、字段解析、字段级评测（`OCRServiceTests` / `BusinessCardFieldParserTests` / `FieldExtractionEvaluatorTests`）
- vCard 导出与转义（`ContactExporterTests` / `ContactExporterEscapingTests`）

> **未验证项**：受当前机器 CoreSimulator instruments 服务（`DTServiceHubClient`）异常影响，
> 命令行实际执行测试可能与模拟器连接失败；`build-for-testing` 编译通过。详见
> [错误分析报告](docs/error-analysis.md)。

## 文档索引（SDD 交付物）

| 文档 | 路径 | 内容 |
|------|------|------|
| 规格说明 | [docs/spec.md](docs/spec.md) | 页面清单、状态机、数据 Schema、需求映射、Reference Test Suite 对应 |
| AI 日志 | [docs/AI-LOG.md](docs/AI-LOG.md) | AI 协作记录、Context Control、AI 能力边界分析 |
| 错误分析报告 | [docs/error-analysis.md](docs/error-analysis.md) | 识别类 / 构建环境类 / 审计问题类错误的根因与修复 |
| 字段抽取评测报告 | [docs/evaluation.md](docs/evaluation.md) | 30 张测试名片字段级准确率评测（真实运行结果，0 幻觉） |
| 功能三实现与验收 | [docs/功能三-实现与验收.md](docs/功能三-实现与验收.md) | 边界检测/透视校正实现说明 + 回 Mac 验收清单 |
| README | 本文件 | 项目总览、结构、构建、测试 |

## 已知限制

- 模拟器无相机，拍摄与权限拒绝/受限分支需真机验证。
- Vision 检测/OCR 结果依赖真实图片，单元测试覆盖确定性逻辑，不逐字符断言概率性输出。
- UI 导航、手势等交互行为以人工验收 / Xcode UI 测试为准。
