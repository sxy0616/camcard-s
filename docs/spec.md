# CamCardReplica 规格说明（SDD Spec）

> 本文档对应《移动应用开发课程作业》第 7 章“具体复刻功能要求”与第 17 章“Reference Test Suite”，
> 以 Specification-Driven Development（SDD）方式记录本项目的可观察行为契约，作为实现与验收的唯一依据。

## 1. 复刻范围

复刻对象是 CamCard 的**“名片数字化与联系人管理”完整闭环**，端到端流程：

```
名片夹 → 拍摄/导入 → 名片区域检测 → 透视/方向校正 → OCR → 字段结构化
      → 人工校正 → 保存 → 名片夹 → 搜索/标签/详情 → 联系人导出
```

不涉及注册、会员、订阅、云同步、CRM、数字名片等第 15 章明确排除的功能。

## 2. 页面清单与导航

| 页面 | 文件 | 职责 |
|------|------|------|
| 名片夹首页 | `Views/CardListView.swift` | 列表、空状态、搜索、标签筛选、扫描入口、删除 |
| 扫描入口 | `Views/ScanEntryView.swift` | 选择“拍摄”或“从相册导入”，可取消 |
| 相机拍摄 | `Views/CameraCaptureView.swift` | 相机权限流程、拍摄、取消、重拍 |
| 相册导入 | `Views/PhotoPickerView.swift` | 相册权限流程、导入、取消、失败提示 |
| 图片预览 | `Views/CardImagePreviewView.swift` | 拍摄/导入结果确认、重拍、重选 |
| 边界检测 | `Views/CardDetectionView.swift` | 自动检测边界、叠画、四点手动微调、确认校正 |
| OCR 识别 | `Views/OCRRecognizeView.swift` | 识别进度、原始文本展示、失败处理 |
| 人工校正 | `Views/CardCorrectionView.swift` | Human-in-the-Loop 字段确认/修改、保存 |
| 名片详情 | `Views/CardDetailView.swift` | 字段展示、图片查看、拨号/邮件/网站、编辑、删除、导出 |
| 名片编辑 | `Views/CardEditView.swift` | 修改字段与备注 |
| 图片查看 | `Views/ZoomableImageView.swift` | 原始/校正图缩放查看 |

## 3. 状态机

### 3.1 扫描流程（`ScanFlowModel`）

| 阶段 | 含义 | 触发 |
|------|------|------|
| `idle` | 未选择图片 | 初始 / 放弃图片 |
| `imageReady` | 已获得图片，等待确认 | `setImage`（先做方向归一化） |
| `confirmed` | 用户确认图片，进入检测 | `confirm` |

附加状态：`processedImage` 保存透视校正结果；`imageForRecognition = processedImage ?? image`。

### 3.2 数据恢复（`CardStore.DataFileStatus`）

| 状态 | 含义 | 写保护 |
|------|------|--------|
| `ready` | 文件缺失（首次启动）或加载成功 | 否 |
| `backupSucceeded` | 解码失败但备份成功 | 是 |
| `backupFailed` | 解码失败且备份失败 | 是 |
| `freshLibrary` | 用户确认后开启新库 | 否 |

原则：**读取失败绝不当作“无数据”继续覆盖原文件**。

## 4. 数据模型 `BusinessCard`

| 字段 | 类型 | 说明 |
|------|------|------|
| `id` | UUID | 唯一标识 |
| `originalImagePath` | String? | 原始图片本地路径 |
| `processedImagePath` | String? | 校正后图片本地路径 |
| `name` / `company` / `jobTitle` | String? | 基本信息 |
| `mobile` / `phone` / `email` / `website` / `address` | String? | 联系方式 |
| `ocrRawText` | String? | OCR 原始输出，供错误分析 |
| `recognitionStatus` | pending / recognized | 待识别 / 已识别 |
| `tags` | [String] | 标签 |
| `notes` | String? | 备注 |
| `createdAt` | Date | 创建时间 |

所有可选字段为空即 `nil`，**禁止 AI 补全原图不存在的信息**。

## 5. 功能需求实现映射

| 要求 | 实现位置 |
|------|----------|
| 7.1 名片夹首页 | `CardListView`：列表/空状态/搜索/新增删除刷新 |
| 7.2 拍摄与导入 | `ScanFlowView` + `CameraCaptureView` + `PhotoPickerView`；权限拒绝分支 |
| 7.3 区域检测与校正 | `CardDetectionService`（Vision 矩形检测 + CIPerspectiveCorrection）+ `CardDetectionView`（叠画/四点拖拽）+ `ImageNormalizer`（方向校正） |
| 7.4 OCR | `OCRService`（Vision，中英） |
| 7.5 字段结构化 | `BusinessCardFieldParser`（规则解析，无大模型） |
| 九、人工校正 | `CardCorrectionView` |
| 十、保存与详情 | `CardDetailView`（含原始/校正图查看、tel/mailto/https 跳转、vCard 导出） |
| 十一、搜索/标签/备注 | `CardStore.search`、`CardStore.addTag/removeTag/removeTagGlobally`、`CardEditView` 备注 |
| 十二、本地持久化 | `CardStore`（JSON）+ `CardImageStore`（图片） |
| 十三、联系人导出 | `ContactExporter`（vCard 3.0） |

## 6. Reference Test Suite 与实现/测试对应

| 编号 | 场景 | 实现 | 自动化测试 |
|------|------|------|-----------|
| T01 | 首次启动空状态 | `CardListView.emptyCardFolder` | `CardStoreTests.testInitialCardsIsEmpty` |
| T02 | 进入扫描页 | `ScanFlowView` / `ScanEntryView` | UI 验证 |
| T03 | 相机/相册权限 | `CameraCaptureView` / `PhotoPickerView` | 真机/模拟器手工验证 |
| T04 | 拍摄进入识别 | `ScanFlowView.cameraView` | UI 验证 |
| T05 | 相册导入 | `PhotoPickerView` | UI 验证 |
| T06 | 边界检测 | `CardDetectionService` + `CardDetectionView` | `CardDetectionServiceTests` |
| T07 | OCR 原始文本 | `OCRService` | `OCRServiceTests` |
| T08 | 字段结构化 | `BusinessCardFieldParser` | `BusinessCardFieldParserTests` |
| T09 | 字段缺失不虚构 | `BusinessCardFieldParser` | `BusinessCardFieldParserTests` |
| T10 | 多电话分类 | `BusinessCardFieldParser` | `BusinessCardFieldParserTests` |
| T11 | 人工校正 | `CardCorrectionView` | `BusinessCardMappingTests` |
| T12 | 保存后列表出现 | `CardListView` onSave | `BusinessCardMappingTests` / `CardStoreTests` |
| T13 | 详情展示全部字段 | `CardDetailView` | UI 验证 |
| T14 | 编辑保存 | `CardEditView` | `CardStoreTests.testUpdateCardPersistsFields` |
| T15 | 搜索 | `CardStore.search` | `CardStoreTests` |
| T16 | 标签 | `CardStore` 标签方法 | `CardStoreTagsTests` |
| T17 | 删除 | `CardStore.delete` | `CardStoreTests` |
| T18 | 持久化重启 | `CardStore` | `CardStorePersistenceTests` / `CardStoreDataProtectionTests` |
| T19 | 导出字段映射 | `ContactExporter` | `ContactExporterTests` / `ContactExporterEscapingTests` |
| T20 | 异常路径 | 各 View + `ScanFlowModel` | `ScanFlowModelTests` / `CardStoreDataProtectionTests` |

> 字段级抽取准确率的真实评测见 [evaluation.md](evaluation.md)（30 张测试名片，0 幻觉）；
> 功能三（边界检测/透视校正）的实现说明与回 Mac 验收清单见
> [功能三-实现与验收.md](功能三-实现与验收.md)。

## 7. 关键设计决策

1. **方向校正前置**：图片进入 `ScanFlowModel` 即用 `ImageNormalizer.upright` 烧制为正立像素，保证预览、检测叠画、透视校正、OCR 共用同一坐标系。
2. **透视校正**：`CIPerspectiveCorrection` 四点映射；越界/退化边界（不在 [0,1] 或含 NaN）直接拒绝，回退原图。
3. **概率性输出处理**：OCR 与字段抽取为概率性结果，必须经人工校正后再保存；原始 OCR 文本长期保留用于分析。
4. **不补全原则**：字段未能从原图确认时为 `nil`，UI 显示“未填写”，导出时不生成对应行。
5. **数据安全**：持久化读取失败进入写保护并备份，避免覆盖唯一数据副本。

## 8. 已知限制

- 模拟器无相机，拍摄相关分支需真机验证。
- Vision OCR/矩形检测结果依赖真实图片，单元测试只覆盖确定性逻辑（坐标换算、校验、布局）。
- UI 层行为（页面导航、权限弹窗、手势拖拽）依赖 Xcode UI 测试或人工验收，当前以单元测试 + 手工验证为准。
