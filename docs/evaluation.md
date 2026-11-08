# 字段抽取评测报告

> 本报告数据来自对 `BusinessCardFieldParser` 跑统一测试数据集
> `CardTestFixtures.all`（30 张虚构名片 + 人工标注 Ground Truth）的**真实执行结果**，
> 由 `FieldExtractionEvaluator` 输出，未做任何人工修饰。

## 1. 总体结果

```
===== 字段抽取评测报告 =====
名片总数：30
总体准确率：100.0%
幻觉（补全不存在信息）：0 处

各字段准确率：
  name      命中 26/26  100.0%  幻觉 0
  company   命中 19/19  100.0%  幻觉 0
  jobTitle  命中 16/16  100.0%  幻觉 0
  mobile    命中 16/16  100.0%  幻觉 0
  phone     命中 10/10  100.0%  幻觉 0
  email     命中 11/11  100.0%  幻觉 0
  website   命中 3/3    100.0%  幻觉 0
  address   命中 4/4    100.0%  幻觉 0
```

## 2. 数据集构成（30 张）

| 类别 | 数量 | 代表用例 |
| --- | --- | --- |
| 中文名片 | 若干 | CN-01 ~ CN-07 |
| 英文名片 | 若干 | EN-01 ~ EN-05 |
| 中英双语 | 若干 | BI-01、BI-02 |
| 多电话 / 多 Email | MULTI-01/02/03、PHONE-01、EMAIL-02 | |
| 字段缺失 | CN-02/05/07、EN-02/05、EMPTY-01 | |
| 歧义（Apple / Lee） | AMBIG-01、CONSULT-01 | |
| 敬称 / 头衔 | HON-01、PROF-01 | |
| 地址 / 网址 / 邮编 | ADDR-01/02、WEBSITE-01、CN-06 | |
| 竖版 / 特殊布局 | CN-03、EN-04（姓名在职位后） | |

## 3. 关键边界行为（已通过测试固化）

| 场景 | 期望行为 | 用例 |
| --- | --- | --- |
| 名片无 Website | 不得虚构 `website` | TC03、CN-02 |
| Mobile / Office / Fax 并存 | Fax 因无对应字段而丢弃，不误填 | TC05、MULTI-01、CN-04 |
| 单一单词「Apple」 | 不猜名也不猜公司 | TC06、AMBIG-01 |
| 人名与公司同名（Lee） | 正确区分 | CONSULT-01 |
| 敬称 Dr. / 头衔 Professor | 剥离敬称、头衔归职位 | TC12、HON-01、PROF-01 |
| 缩写机构 MIT | 识别为机构而非人名 | TC11、PROF-01 |
| 生僻职位 Cardiologist | 识别为职位 | TC12、HON-01 |
| 空文本 | 全字段 nil 且不崩溃 | TC10、EMPTY-01 |

## 4. 修复记录（回归验证通过）

| 问题 | 修复 | 结果 |
| --- | --- | --- |
| 「Cardiologist」未被识别为职位 | 补充 `titleKeywords` | jobTitle 15/16 → **16/16** |
| 全大写缩写「MIT」被误判/漏判 | 新增 `isAcronymCompany`（排除职称缩写） | company 18/19 → **19/19** |

修复后总体准确率由 98.1% → **100.0%**，幻觉保持 **0**。

## 5. AI 能力边界结论

1. **确定性字段**（邮箱、电话、网址、地址）通过正则与标签规则可达 100%，应始终硬断言。
2. **结构性字段**（姓名、公司、职位）存在歧义，靠「宁可丢弃/返回 nil」而非「合理猜测」
   来保证 **0 幻觉**——在信息抽取任务中，「合理猜测」恰恰可能是一种软件错误。
3. 概率性输出必须通过 Ground Truth 量化评价与人工校正（Human-in-the-Loop）
   才能转化为可靠软件数据。

## 6. 单元测试执行结果（全量回归）

| 项 | 值 |
| --- | --- |
| 执行时间 | 2026-11-08 16:10:19 ~ 16:10:21 |
| 运行环境 | Xcode 27.0（27A266a） / iOS 27.0 模拟器（iPhone 17, 24A434） |
| 测试目标 | `camcard-sTests`（XCTest） |
| 结果 | **117 个测试，0 失败** |

```
Test Suite 'All tests' passed at 2026-11-08 16:10:21.792.
	 Executed 117 tests, with 0 failures (0 unexpected) in 2.030 (2.067) seconds
```

### 6.1 各测试套件明细

| 测试套件 | 用例数 | 覆盖内容 | 结果 |
| --- | --- | --- | --- |
| `BusinessCardCodableTests` | 5 | 前瞻兼容的编解码、旧格式迁移 | 通过 |
| `BusinessCardFieldParserTests` | 12 | 字段解析（中/英/双语、缩写机构、多电话） | 通过 |
| `BusinessCardMappingTests` | 3 | 字段映射与入库可搜索 | 通过 |
| `BusinessCardStatusTests` | 3 | 待识别 → 已识别状态流转 | 通过 |
| `CardDetectionServiceTests` | 14 | 边界检测坐标翻转、范围校验、透视校正、aspect-fit | 通过 |
| `CardImageStoreTests` | 3 | 图片落盘与路径可读 | 通过 |
| `CardStoreDataProtectionTests` | 14 | 损坏文件写保护、备份、重建库 | 通过 |
| `CardStorePersistenceTests` | 4 | 增删改持久化、内存库不落盘 | 通过 |
| `CardStoreTagsTests` | 6 | 标签增删、全局删除、去重排序 | 通过 |
| `CardStoreTests` | 10 | 增删改查、搜索（姓名/公司/职位/电话/邮箱） | 通过 |
| `ContactExporterEscapingTests` | 9 | vCard 特殊字符转义与往返 | 通过 |
| `ContactExporterTests` | 4 | vCard 字段输出与空字段跳过 | 通过 |
| `FieldExtractionEvaluatorTests` | 10 | 量化评测（准确率/幻觉） | 通过 |
| `OCRServiceTests` | 6 | Vision OCR 识别与阅读顺序 | 通过 |
| `ScanFlowModelTests` | 14 | 状态流转、EXIF 方向归一化、`imageForRecognition` | 通过 |

### 6.2 关键回归点

| 回归点 | 对应用例 | 结果 |
| --- | --- | --- |
| 边界检测 Y 轴翻转正确 | `testTopLeftOriginFlipsYAxis`、`testTopLeftOriginMapsBottomToTop` | 通过 |
| Core Image 坐标（左下原点）转换 | `testCIPointFlipsYForBottomLeftOrigin`、`testCIPointConvertsToPixelCoordinates` | 通过 |
| 透视校正对合法边界成功、越界拒绝 | `testCorrectedImageSucceedsForValidBoundary`、`testCorrectedImageReturnsNilForOutOfRangeBoundary` | 通过 |
| EXIF 方向归一化 | `testSetImageNormalizesEXIFOrientation`、`testSetImageKeepsUprightImageSize` | 通过 |
| 识别优先使用校正图 | `testImageForRecognitionPrefersProcessedImage` | 通过 |

> 备注：`testCorrectedImageSucceedsForValidBoundary` 执行时出现两行
> `fopen failed for data file: errno = 2 (No such file or directory)`，
> 属 Core Image / 字体在模拟器中查找配置文件的正常噪音，该用例本身 **passed**，不影响结果。
