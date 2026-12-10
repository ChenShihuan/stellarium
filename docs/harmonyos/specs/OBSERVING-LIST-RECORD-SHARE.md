# HarmonyOS 观测计划与观测记录（插件 + ArkUI）设计方案

- **状态：** 实施中（2026-12-10）。C++ 无头插件、模型持久化、`.sol`/`.ol` 编解码、OHOS 命令面、ArkTS store/controller、观测计划页、观测记录页、记录观测弹窗、旧 Preferences 自动迁移、记录分享图（目标聚合 + v2 QR + PNG iTXt）与「从分享图导入」已完成；时间栏按观测地时区刷新按用户要求挂起。
- **范围：** C++ `ObservingPlanner` 无头插件、OHOS ArkUI 观测面板、`.sol`/`.ol` 兼容、观测记录分享图/二维码/PNG iTXt。
- **依据：** 桌面 Stellarium `ObsListDialog` 的观测列表语义、用户提供的 `observingList_测试.sol`、现行 OHOS 观测列表面板。
- **实施进度（2026-12-10）：** 阶段 1（插件骨架、模型、JSON 持久化、`.sol`/`.ol` codec、sample 回环测试）完成；阶段 2 的命令分发、快照接口与旧 Preferences 迁移命令完成；阶段 3 的 `ObservationPlanStore` / `ObservationLogStore` / `ObservingPlannerController` 完成；阶段 4 的观测计划页、观测记录页、记录观测弹窗、历史/优先级/日期/备注、WUT 与详情两个加入入口、记录导入导出与真机验收完成；旧观测列表页及 `ObjectPanel` / `ConfigFallbackPanel` 中的旧 store 入口已移除。阶段 5 的记录分享图完成：分享卡按目标聚合重复条目并显示观测次数/最近时间/地点，v2 QR 带目标 + 秒级观测时间 + 模拟标记，PNG 在 IEND 前写入 keyword `stellarium-observing` 的完整 `.sol`，记录页提供「从分享图导入」；v2 深链导入为独立 `shared-*` 列表；`exportObservingShareCard [listId]` 可按列表导出固定路径 PNG 供 CLI 验收。旧 `ObservingListStore` / `ObservingListController`、旧 v1 分享链接与旧分享/扫码/导出包装已删除，不再保留兼容层。宿主测试：`plugins/ObservingPlanner/test/CodecRoundTrip`、`StoreRoundTrip`、`scripts/test-ohos-observing-planner.mjs`、`test-ohos-observing-plan-ui.mjs`、`test-ohos-observation-share.mjs`；命令目录 489 条；完整引擎/HAP 构建与真机计划/记录/分享/扫码导入流程通过。

## 0. 背景与结论

桌面 Stellarium 的观测列表不是“待观测清单”，而是**观测事件记录**：

- 可以存在多个观测列表；
- 进入编辑状态后，`Add object` 把当前选中天体作为一次观测加入；
- 每条记录保存当前 `jd`、`StelLocation` 行、J2000 `ra/dec`、`magnitude`、`fov`、`landscapeID` 等；
- 同一目标可以重复加入，表示不同时间/地点的重复观测；
- `.sol` 导出单个列表，`.ol` 导出全部列表；`.json` 仅作为旧格式导入入口。

用户提供的 sample 中有 4 条记录，其中 `HIP 32349` 出现两次，`jd` 与地点行不同，直接证明重复观测语义。

因此 OHOS 端拆成两层：

| 层 | 名称 | 语义 |
|---|---|---|
| 计划层 | **观测计划** | 准备观测什么；目标唯一；多计划，一个 active |
| 记录层 | **观测记录** | 实际观测了什么；多列表，条目可重复；桌面 `.sol`/`.ol` 兼容 |

“已观测”不是计划目标的持久布尔值，而是由观测记录推导。

## 1. 范围与非目标

### 1.1 本期范围

- 新增 C++ `ObservingPlanner` 插件，无头运行，不提供桌面 Qt UI。
- 观测计划：多计划、目标、优先级、备注、可选计划日期；不做自动提醒/排程。
- 观测记录：多列表、重复条目、桌面 `.sol`/`.ol` 导入导出。
- OHOS ArkUI：观测计划页、观测记录页、记录观测弹窗、天体详情入口。
- 旧 OHOS 观测列表数据迁移。
- 观测记录分享图/二维码/PNG iTXt 完整数据。
- 移除原有书签功能（面板、存储、命令、资源与入口）。
- 修复“地点切换后时间栏仍使用设备时区”的显示问题。

### 1.2 非目标

- 不提供 PC 端 Qt 插件 UI（后续补）。
- 不做观测计划文件导出；后续若做，使用独立 schema 和扩展名，不复用 `.sol`/`.ol`。
- 不做计划自动提醒、排程、云同步。
- 不保留书签功能；原书签面板、存储和命令一并移除。
- 不新增联网行为。

## 2. 领域模型

```text
ObservationPlan（观测计划）
  └─ PlanTarget[]（唯一目标）
ObservationList（观测记录列表，桌面兼容）
  └─ ObservationEntry[]（观测事件，可重复）

PlanTarget.status 由 ObservationEntry 推导：
  是否存在记录 / 最近记录时间 / 记录次数 / 最近地点与星等
```

### 2.1 观测计划

- 支持多个计划，只有一个 `activePlanId`。
- 目标在计划内唯一；同一目标可出现在多个计划。
- 计划字段：
  - 名称、描述、创建/修改时间；
  - 目标：目标身份、优先级（高/中/低）、计划备注、可选计划日期；
  - 不存“已观测”布尔值。
- 默认计划：“我的观测计划”；用户可新建/重命名/删除。

### 2.2 观测记录

- 支持多个列表；默认列表“我的观测记录”。
- 每个条目 = 一次观测事件；同一目标可重复。
- 条目字段严格对齐 `.sol` 官方对象，扩展仅 `ohos.notes`、`ohos.timeMode`。
- 列表导入/导出为 `.sol`（单列表）/ `.ol`（全部列表）。

## 3. 数据结构

### 3.1 观测记录

```cpp
struct ObservationEntry {
  QString entryId;            // 本地 UUID，不导出
  QString designation;
  QString name;               // 英文名
  QString nameI18n;           // 本地化名
  QString type;               // 英文对象类，如 Star/Nebula/Planet/CustomObject
  QString objtype;            // 本地化类型描述
  QString ra;                 // J2000 HMS，对应 jd
  QString dec;                // J2000 DMS
  QString magnitude;          // 唯一记录视星等，可为空
  QString constellation;
  double jd = 0;              // UTC 观测时刻；0 = 未记录时间
  QString locationLine;       // StelLocation::serializeToLine() 原样
  QString landscapeID;
  double fov = 0;
  bool isVisibleMarker = false;
  QString notes;              // ohos 扩展
  QString timeMode;           // "live" | "simulated"；实时省略导出
};

struct ObservationList {
  QString id;                 // OLUD
  QString name;
  QString description;
  QString creationDate;
  QString lastEdit;
  QString sorting;
  QVector<ObservationEntry> entries;
};
```

### 3.2 观测计划

```cpp
struct PlanTarget {
  QString targetKey;          // 规范化目标身份
  QString designation;
  QString name;
  QString nameI18n;
  QString type;
  QString objtype;
  QString catalogId;
  double magnitude = -999;    // 计划展示用目录星等
  QString constellation;
  double raHours = 0;         // 仅自定义/手动坐标目标
  double decDegrees = 0;
  bool hasManualCoords = false;
  QString priority;           // high/medium/low
  QString plannedDate;        // 可选 YYYY-MM-DD
  QString notes;              // 计划备注
  qint64 addedAt = 0;         // 内部排序，不导出
};

struct ObservationPlan {
  QString id;
  QString name;
  QString description;
  QString creationDate;
  QString lastEdit;
  QVector<PlanTarget> targets;
};

struct PlanTargetSummary {
  bool observed;
  int observationCount;
  double latestJd;
  QString latestLocationLine;
  QString latestMagnitude;
  QString latestNotes;
};
```

### 3.3 持久化

插件用户数据目录下：

```text
observing-planner/
  observation-plans.json      # { version, activePlanId, plans: [...] }
  observation-lists.json      # { version, defaultListId, lists: [...] }
  backups/                    # 迁移/写入前备份
```

- 原子写：临时文件 + rename。
- 文件带 `version`，向后兼容增量字段。
- 不把大列表放入 Preferences；ArkUI 只通过命令读取快照。

## 4. C++ 插件设计（无头）

```text
plugins/ObservingPlanner/
  src/ObservingPlanner.hpp/.cpp        StelModule 入口、命令分发
  src/ObservationPlanStore.hpp/.cpp    计划模型/持久化
  src/ObservationLogStore.hpp/.cpp     记录列表/条目/重复观测
  src/ObservingPlannerCodec.hpp/.cpp   .sol/.ol JSON 编解码
  src/ObservingPlannerTypes.hpp
```

职责：

- 持有计划与记录数据；
- 采集当前观测快照（JD、location 行、J2000 坐标、星等、FOV、地景、模拟状态）；
- `.sol`/`.ol` 导入导出与旧格式兼容；
- 为 OHOS 暴露只读快照与写入命令；
- 不 import ArkUI/NAPI，不创建 Qt UI。

桌面端加载该插件时无界面、无副作用；后续再补 Qt UI。

### 4.1 记录采集

`appendObservationEntry` 在 C++ 内完成：

- `jd = core->getJD()`；
- `locationLine = core->getCurrentLocation().serializeToLine()` 原样；
- `ra/dec` 取选中天体当前 J2000 坐标；
- `magnitude` 优先用户覆盖值，否则当前视星等/目录星等；
- `constellation = core->getIAUConstellation(...)`；
- `fov = movementMgr->getCurrentFov()`；
- `landscapeID = landscapeMgr->getCurrentLandscapeID()`；
- `timeMode` 根据模拟时间状态写 `simulated`；
- `isVisibleMarker` 与桌面一致。

ArkTS 不重组 `locationLine`，不拼 `.sol` 字段。

## 5. OHOS 命令面

| 命令 | 语义 |
|---|---|
| `getObservingPlannerState` | 聚合计划、活动列表、摘要、活动记录列表 |
| `getObservationPlans` | 计划列表 |
| `createObservationPlan` / `updateObservationPlan` / `deleteObservationPlan` | 计划管理 |
| `setActiveObservationPlan` | 切换 active 计划 |
| `addPlanTarget` / `removePlanTarget` / `updatePlanTarget` | 计划目标 |
| `getObservationLists` | 记录列表 |
| `createObservationList` / `renameObservationList` / `deleteObservationList` | 列表管理 |
| `getObservationEntries` | 条目快照 |
| `appendObservationEntry` | 记录一次观测 |
| `updateObservationEntry` / `deleteObservationEntry` | 编辑/删除条目 |
| `getTargetObservationHistory` | 某目标跨列表历史 |
| `importObservations` | 导入 `.sol` / `.ol` / 旧 `.json` |
| `exportObservationList` | 导出 `.sol` 或 `.ol` |
| `migrateLegacyObservingRecords` | 旧 OHOS 数据迁移 |

响应统一为 JSON；写入命令返回 `ok/error` 与必要的刷新快照。文件选择器与保存路径由 ArkTS port 处理，C++ 只处理内容。

## 6. `.sol` / `.ol` 兼容

### 6.1 导出

- 当前列表 → `.sol`：
  - `defaultListOlud: ""`；
  - `shortName: "Observing list for Stellarium"`；
  - `version: "2.1"`；
  - 一个 `observingLists` 条目，包含列表元数据和 `objects`；
  - 条目按存储顺序输出，重复目标保留。
- 全部列表 → `.ol`：完整 `observingLists` + `defaultListOlud`。
- 条目字段：
  - `designation/name/nameI18n/type/objtype/ra/dec/magnitude/constellation/jd/location/landscapeID/fov/isVisibleMarker`；
  - `location` 为上游 `StelLocation::serializeToLine()` 原样；
  - `ohos` 仅 `notes`、`timeMode`（模拟时）；
  - 不写 `observedAt`、`observedJd`、经纬度副本、`offsetMinutes`、`coordSource`、`addedAt`。

### 6.2 导入

- 支持 `.sol`、`.ol`、旧 `.json`；
- 保留列表元数据、条目顺序和重复条目；
- 解析 `jd`、`location`、`ra/dec`、`magnitude`、`fov`、`landscapeID`、`isVisibleMarker`；
- 生成新的 entry UUID（桌面对象无本地 UUID）；
- 同 ID 列表冲突时提供“追加 / 替换 / 新建副本”，不静默覆盖；
- 导入到计划时按目标去重；导入到记录时保留重复。

### 6.3 桌面端限制

- 桌面读取 `.sol` 时忽略 `ohos`，正常显示目标/坐标/星等/日期/地点；
- 桌面编辑并保存列表会按 `observingListItem` 重建对象，`ohos` 扩展丢失；
- 需要在文档中说明“完整记录请保留星象仪导出的原文件”。

### 6.4 计划导出（本期不做）

本期不提供计划文件导出。后续若实现：

- 使用独立 schema，不复用 `.sol`/`.ol`；
- 顶层增加 `ohos.fileKind: "observation-plan"` 和 `schemaVersion`；
- 建议扩展名如 `.oplan`，避免桌面误认为观测记录；
- 字段以计划目标为主，不写 `jd`/`location` 等观测字段。

## 7. 观测计划功能

### 7.1 计划管理

- 多计划列表；当前 active 计划。
- 新建：名称（必填）、描述/可选日期。
- 重命名、删除；删除需二次确认。
- 默认计划“我的观测计划”。

### 7.2 计划目标

- 来源：今晚推荐、搜索、天体详情。
- 字段：目标、优先级、计划备注、可选计划日期。
- 目标去重：同一计划内同一目标只保留一条。
- 状态展示：
  - 未观测；
  - 已观测 · 最近时间 · N 次；
  - 最近地点/星等摘要。
- 观测状态全局推导，不随计划切换改变。

### 7.3 与记录的交联

- 记录观测后，目标自动加入 active 计划（默认开启，弹窗可取消）。
- 计划目标“记录观测”打开同一记录弹窗。
- 计划目标“历史”打开跨列表记录列表。
- 删除观测记录条目后，计划状态自动重新推导。

## 8. ArkUI 界面设计

### 8.1 信息架构

```text
观测面板
├─ 观测计划
│  ├─ 计划切换 / 新建 / 管理
│  ├─ 今晚可见摘要
│  ├─ 筛选：全部 / 未观测 / 已观测
│  └─ 目标卡片
├─ 观测记录
│  ├─ 列表切换 / 新建 / 导入 / 导出
│  ├─ 记录卡片（按时间倒序）
│  └─ 记录当前目标
└─ 今晚推荐（WUT，保留）
```

原书签面板与入口已移除。

### 8.2 观测计划页（手机优先）

- 计划选择器 + 新建按钮。
- 摘要：`N 个目标 · M 已观测`，今晚可见数量。
- 目标卡片：
  - 第一行：名称、类型/星等/星座；
  - 第二行：今晚高度/方位或计划日期；
  - 状态徽标：未观测 / 已观测 · 时间 · 次数；
  - 主按钮：`记录观测` / `再次记录`；
  - 溢出菜单：历史、计划备注、移除。
- 筛选 chip：全部 / 未观测 / 已观测。
- 空状态：提示从今晚推荐/搜索/详情加入。

### 8.3 观测记录页

- 列表选择器 + 新建/重命名/删除。
- 记录卡片：
  - 目标名、当地观测时间（由 `jd + location` 时区换算）、地点名、星等、备注；
  - 重复目标显示为独立卡片，可标注“第 N 次”；
  - 点击恢复观测状态；菜单编辑备注/星等、删除。
- 顶部主按钮：`记录当前目标`。
- 导入/导出入口：
  - 导出当前 `.sol`；
  - 导出全部 `.ol`；
  - 导入 `.sol/.ol/.json`，选择“作为观测记录 / 仅加入观测计划”。

### 8.4 记录观测弹窗

两个入口共用：

1. 计划目标卡 `记录观测`；
2. 天体详情操作面板 `记录观测`。

字段：

- 目标（只读）；
- 观测列表（默认上次使用，可切换）；
- 时间：实时 / 模拟（默认跟随引擎）；
- 地点：当前观测点，只读显示；
- J2000 坐标：自动采集，可展开；
- 星等：滚轮；默认星图值，可清除；
- FOV / 地景：自动采集；
- 备注：多行；
- 同时加入 active 计划（默认勾选）；
- 保存 / 取消。

保存后：追加记录、刷新计划状态、提示“已记录到《列表》 · 时间”。

移动端：

- 居中卡片/底部面板，主按钮大尺寸；
- 星等滚轮复用 `ObservationAidBlock` 的多列 `TextPicker`；
- 卡片列表，不使用桌面表格；
- 删除/清空二次确认。

### 8.5 天体详情面板

- 主操作：`记录观测`；
- 次操作：`加入观测计划`（未加入时）；
- 已在计划：显示“已在计划 · 已观测 N 次”；
- 记录后默认自动加入 active 计划。

## 9. 时间与地点

### 9.1 记录

- `jd`：UTC Julian Day；
- `locationLine`：上游 `StelLocation::serializeToLine()` 原样；
- 不存墙钟时间、不存 `offsetMinutes`；
- `coordSource`、`addedAt` 仅内部使用，不进入 `.sol`。

### 9.2 `location` 行

12 个制表符字段，与上游一致：

1. name
2. state
3. region
4. role
5. population/1000
6. 纬度 `N/S`
7. 经度 `E/W`
8. 光污染亮度（科学计数法）
9. IANA 时区
10. 星球
11. landscapeKey
12. 结束空字段

导入解析遵循 `StelLocation::createFromLine()`；第 8 字段存在上游“写入亮度、解析 Bortle 指数”的不对称，读取时可兼容整数 1–9 与浮点亮度。

### 9.3 显示

- 用 `jd + location` 第 9 字段的 IANA 时区换算当地民用时间；
- 时区为空/无效时回退 UTC 或设备时区，并明确标注；
- 非地球观测点使用 UTC 或任务时间；
- 修复时间栏/地点面板时区不一致：
  - 自定义/地图/GPS 点不再默认 `system_default`；
  - 解析最近地点时区或显式 `UTC±N`/LMST 回退；
  - 地点切换后立即刷新时间栏与 Dock 时钟。

## 10. 分享图 / 二维码 / PNG iTXt

### 10.1 观测记录分享

- 选择观测记录列表（会话）。
- 卡片按目标聚合重复条目，显示最近一次时间/地点/星等，并标注“观测 N 次”。
- QR：紧凑 App Linking（仅 v2），目标 + 观测时间（秒级）+ 模拟标记；容量不足时按目标截断。旧 v1 分享链接不兼容，导入时提示无法识别。
- 导入的目标/时间写入独立 `shared-*` 记录列表，避免不同来源混入同一列表。
- PNG iTXt：
  - keyword：`stellarium-observing`；
  - 内容：该列表的完整 `.sol` JSON（含所有重复条目、notes、timeMode）；
  - 默认开启；
  - 导入入口“从分享图导入”，读取 iTXt；无数据块时提示图片被压缩；
  - 聊天软件压缩/截图会丢失数据块，QR 仍可导入目标/时间。

### 10.2 观测计划分享

后续可选。若实现：

- 分享卡展示计划目标与计划日期；
- QR 只带目标；
- PNG iTXt 使用独立 `ohos.fileKind: "observation-plan"`，不与 `.sol` 混淆；
- 本期不实现计划文件导出。

### 10.3 隐私

- 图片 iTXt 会包含备注和地点，默认开启但分享界面说明；
- 不新增网络；数据只随用户分享的图片外发；
- 建议提供“嵌入完整记录”开关，默认勾选。

## 11. 迁移

1. 读取旧 Preferences `observingList`（`{version:1, records, heroKey}`）。
2. 调用 `migrateLegacyObservingRecords`：
   - 所有目标 → 默认计划“我的观测计划”（去重）；
   - `observedAt >= 0` 的记录 → 默认记录列表“历史观测记录”的条目；
   - 保留时间、地点、坐标、星等、备注、模拟状态；
   - 旧 `notes` 复制到最近观测条目，同时保留计划备注（如需要）。
3. 迁移前备份旧 JSON；迁移成功后在设置中记录版本。
4. 旧书签数据不再读取，也不迁移；书签 Preferences 与 `bookmarks.json` 保留在用户目录中，不做静默删除。

## 12. 测试与验收

### 13.1 C++ codec

- 使用 `observingList_测试.sol` 回环：
  - 4 条记录完整保留；
  - `HIP 32349` 两条记录不合并；
  - `jd`、`location` 原字符串一致；
  - `type/objtype` 语言字段一致；
  - `.sol` 导出 `defaultListOlud: ""`；
  - `.ol` 导出全部列表。

### 13.2 计划/记录

- 多计划创建/切换/删除；
- 计划目标唯一、跨计划可重复；
- 记录条目不合并；删除后计划状态重新推导；
- 两个记录入口产生相同结构；
- 导入 `.sol` 为记录时保留重复；为计划时去重；
- 旧 Preferences 迁移成功且可回滚。

### 13.3 ArkUI / 真机

- 手机端计划/记录/今晚推荐三页签；
- 计划卡片记录按钮、详情面板记录入口；
- 星等滚轮、备注、列表切换；
- 分享图 PNG iTXt 可被“从分享图导入”读取（纯函数回环 + PNG 解析测试）；
- QR 导入目标/时间/模拟标记（v2 App Linking → 新观测记录列表）；
- 时间栏跟随地点时区（按用户要求挂起，不属于本轮验收）；
- UI contract 锚点、i18n、命令目录、构建通过。

## 13. 实施阶段

1. **C++ 插件骨架**：CMake、StelModule、模型、JSON 持久化、`.sol`/`.ol` codec；sample 回环测试。
2. **命令与迁移**：OHOS 命令分发、旧数据迁移、快照接口。
3. **ArkTS 基础**：`ObservationPlanStore`、`ObservationLogStore`、`ObservingPlannerController`、端口与 hooks。
4. **ArkUI**：计划页、记录页、记录弹窗、详情面板入口；移除原书签入口。
5. **分享/时间**：记录分享图、QR、PNG iTXt、时区显示修复。
6. **真机验收**：sample 导入、跨时区、重复观测、迁移、分享图导入。

## 14. 待定与后续

- PC Qt 插件 UI（后续）。
- 计划文件导出（后续，独立 schema/扩展名）。
- 计划自动提醒/排程。
- 多设备同步/云备份（不新增网络前不实施）。
- 计划分享图（后续）。
