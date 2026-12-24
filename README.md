# 智宿联动 LinkLab

> 《鸿蒙高级应用开发工程师认证》期末大作业 · 选题 **主题三：联动实验室**
> 一个基于 HarmonyOS ArkTS / ArkUI 的「智能宿舍多设备联动规则实验台」：可调环境、配规则、跑引擎、看冲突裁决与执行明细，并把全部状态持久化到本地。

| 项目信息 | 内容 |
| --- | --- |
| 作品名称 | 智宿联动 LinkLab |
| 指定主题 | 联动实验室（智能宿舍多设备联动） |
| 包名 | `com.tyx.linklab` |
| 技术栈 | ArkTS / ArkUI（Stage 模型，API 17 · HarmonyOS 5.0.5） |
| 持久化 | `@kit.ArkData` Preferences（`linklab_store` / `app_state_v1`） |
| 测试 | Hypium 1.0.21 + hamock 1.0.0，本地单元测试 14 条（全部通过） |
| 作者 | 陶雨翔（学号 20230313116 · 23物联1） |
| GitHub | 账号 [tyx17050-dotcom](https://github.com/tyx17050-dotcom)，仓库 <https://github.com/tyx17050-dotcom/smart-dorm-linklab> |

---

## 1. 项目简介

宿舍里空调、照明、窗帘、空气净化器往往各管各的：闷热时空调开了但窗帘没关，光线暗时台灯亮了却被"离家模式"一键关掉，空气质量变差时净化器和空调还会"抢"同一路电源。LinkLab 把这类问题抽象成一个**可实验、可观察、可复现**的规则引擎工作台：

- 用户先设定模拟环境（温度、光照、AQI、是否有人），或直接载入预设场景；
- 规则库中每条规则由「触发条件（1~2 个，AND）」和「设备动作（1~5 个）」组成，可启停、可编辑、可新建；
- 点击「运行联动引擎」后，引擎按**优先级**顺序执行命中规则，对同一设备属性的重复控制做**冲突仲裁**（先执行者占用，后执行者被跳过并记录冲突）；
- 每次演练生成一条**执行记录**，包含环境快照、命中规则顺序与条件实测值、每个动作的 `#seq` 生效/保持/跳过明细、冲突裁决（赢家/输家/保留值/请求值）以及执行前后设备状态；
- 所有环境、设备、规则、记录、场景通过 Preferences 持久化，**结束进程重新打开可完整恢复**；存档损坏或版本不兼容时自动降级为默认数据并给出提示。

## 2. 功能特性

| 模块 | 能力 |
| --- | --- |
| 控制台 | 环境 4 项滑杆（温度 10~40℃、光照 0~1000 lx、AQI 0~300）+ 有人 Toggle；`▸ 运行联动引擎` 一键演练；通知条展示上次结果（命中 N 条规则 / 执行 M 个动作 / 仲裁 K 处冲突）；设备状态 2×2 卡片（空调、照明灯、窗帘、净化器）；「上次执行」摘要卡 |
| 规则库 | 5 条内置规则（P50~P100）；统计"共 N 条 · 启用 M 条"；每条规则展示优先级徽标、条件、动作、**静态冲突提示**（与哪条规则在哪个设备属性上冲突、对方优先）、启停开关、编辑、删除（AlertDialog 确认）、底部裁决规则说明 |
| 规则编辑器 | `bindSheet` 半模态面板：名称（≤20 字）、说明、优先级 Slider（0~100，步长 5）、启用开关、条件行（指标 Select + 运算符 Select + 数值步进器，最多 2 个条件 AND）、动作行（设备 Select + 属性 Select + 开关按钮或数值步进器，最多 5 个动作，同规则内不可重复控制同一属性）；校验失败时在保存按钮上方固定显示具体错误，不关闭面板 |
| 执行记录 | 按时间倒序展示最近 20 条记录；每条记录含环境快照、命中规则顺序（含每条件实测值与 ✓/✗）、动作明细（`#seq`、生效/保持/跳过徽标、跳过原因与冲突方规则 ID）、冲突裁决块、执行后设备状态；支持「清空记录」二次确认 |
| 演练场景 | 3 个预设场景（夏夜自习、午后空寝、闷热归寝）；「载入并运行」一键执行并回到控制台；「保存当前环境为场景」（名称 ≤12 字、不可重名、上限 8 个、可删除自定义场景）；「数据与存储」说明卡 + 「恢复默认数据」二次确认 |
| 持久化与恢复 | 每次状态变化（调参结束、运行引擎、规则增删改、启停、场景增删、清空/重置）立即 `put + flush`；启动时 `aboutToAppear → bootstrap → StateRepository.load → parseState`，成功后右上角显示「● 已恢复存档」徽标 |
| 异常处理 | 环境/规则校验失败抛出中文原因并在通知条 + Toast 呈现；存档 JSON 损坏、版本不兼容、字段越界、设备缺失、规则 ID 重复等均降级为默认数据并携带 `warning` 展示；Preferences 读写异常同样兜底 |

## 3. 界面预览

截图均由 `scripts/capture-screenshots.ps1` 在模拟器上自动操作并抓取（1254×2712）。

| 截图 | 说明 |
| --- | --- |
| ![控制台-首启](docs/screenshots/01-dashboard.jpeg) | 首次启动：默认「夏夜自习」环境（30℃ / 20 lx / AQI 45 / 有人），设备均待机，右上角为 `v1.0 · MOCK` |
| ![控制台-运行后](docs/screenshots/02-dashboard-after-run.jpeg) | 点击「运行联动引擎」：命中 3 条规则、执行 5 个动作、仲裁 1 处冲突，设备卡片实时变为"运行中" |
| ![执行记录-冲突](docs/screenshots/03-logs-conflict.jpeg) | 执行明细：命中顺序（夜间助眠 P80 → 高温制冷 P70 → 昏暗补光 P60）、#1~#7 动作、跳过项与冲突裁决 |
| ![规则库](docs/screenshots/04-rules.jpeg) | 规则库：5 条内置规则、启停开关与静态冲突提示 |
| ![规则编辑器](docs/screenshots/05-rule-editor.jpeg) | 新建规则面板（`bindSheet`）：名称、优先级滑杆、条件行、动作行 |
| ![新建后规则库](docs/screenshots/06-rules-after-create.jpeg) | 保存后规则立即可见（共 6 条 · 启用 6 条），并自动写入存档 |
| ![规则库底部](docs/screenshots/07-rules-custom-bottom.jpeg) | 规则库底部：夜间助眠、离家节能与新建的「自定义规则001」 |
| ![场景](docs/screenshots/08-scenarios.jpeg) | 演练场景：3 个预设 + 保存当前环境为场景 + 数据与存储说明 |
| ![午后空寝运行](docs/screenshots/09-dashboard-afternoon-conflict.jpeg) | 载入「午后空寝」并运行：命中 4 条规则、6 个动作、3 处冲突，设备全部关闭 |
| ![午后冲突明细](docs/screenshots/10-logs-priority-conflict.jpeg) | 冲突明细：离家节能(P100) 覆盖 高温制冷(P70)、空气净化(P50)、自定义规则001(P50) 的电源请求 |
| ![重启后恢复](docs/screenshots/11-restored-dashboard.jpeg) | `aa force-stop` 后重新启动：右上角显示「● 已恢复存档」，环境、设备与规则全部恢复 |
| ![重启后记录](docs/screenshots/12-restored-logs.jpeg) | 重启后执行记录仍在（含新建的「自定义规则001」参与命中） |

**演示视频**：[docs/demo/linklab-demo.mp4](docs/demo/linklab-demo.mp4)（约 59 s，630×1360，由 `scripts/record-demo.ps1` 自动操作 + 设备端连续抓帧 + ffmpeg 合成）。

## 4. 规则引擎设计

### 4.1 执行语义（与源码 `entry/src/main/ets/domain/RuleEngine.ets` 一致）

1. 仅 `enabled = true` 的规则参与匹配；规则内多个条件为 **AND** 关系（`isRuleMatched`）。
2. 命中规则按 `priority` **降序**排序；优先级相同时**规则 ID 字典序较大者先执行**（`compareExecutionOrder`：`a.priority !== b.priority ? b.priority - a.priority : (a.id > b.id ? -1 : 1)`）。
3. 每个动作针对 `deviceId.field`。该属性一旦被更早执行的规则写入（`claims` 登记），后续规则对同一属性的动作**跳过**（`applied = false`），若请求值与该属性已保留值不同，则追加一条 `ConflictRecord`（赢家/输家/保留值/请求值）。
4. 动作写入设备时按各设备属性取值范围 `clamp` 并四舍五入（`writeDeviceField`）。
5. 每次执行都生成 `ExecutionLog`：`traces`（命中规则及每条件实测）、`outcomes`（每次动作尝试，`seq` 从 1 递增）、`conflicts`、`devicesBefore/After`、`summary`。
6. 入参 `rules / env / devices` **不被修改**：引擎先 `cloneDevices`，UI 仅在成功后用 `log.devicesAfter` 替换状态。
7. 静态冲突分析 `findRuleConflicts(rules)` 的裁决方向与执行时一致，供规则库提前提示。

### 4.2 内置规则

| 规则 | 优先级 | 条件 | 动作 |
| --- | --- | --- | --- |
| r-004 夜间助眠 | P80 | 光照 ≤30 且 有人 ==1 | 照明 开、照明亮度→20%、窗帘开合度→20% |
| r-001 高温制冷 | P70 | 温度 ≥28 | 空调 开、空调温度→26℃ |
| r-002 昏暗补光 | P60 | 光照 ≤120 且 有人 ==1 | 照明 开、照明亮度→80% |
| r-003 空气净化 | P50 | AQI ≥100 | 净化器 开、档位→2 档 |
| r-005 离家节能 | P100 | 有人 ==0 | 空调 关、照明 关、净化器 关、窗帘 0% |

### 4.3 内置场景与典型结果

| 场景 | 环境 | 命中规则（执行顺序） | 结果 |
| --- | --- | --- | --- |
| 夏夜自习 | 30℃ / 20 lx / AQI 45 / 有人 | r-004, r-001, r-002 | 3 条命中、5 个动作、1 处冲突（照明亮度保留 20%，覆盖 r-002 的 80%） |
| 午后空寝 | 31℃ / 650 lx / AQI 150 / 无人 | r-005, r-001, r-003 | 4 条命中、6 个动作、3 处冲突（离家节能 P100 覆盖电源请求） |
| 闷热归寝 | 29℃ / 320 lx / AQI 130 / 有人 | r-001, r-003 | 两条规则命中且互不冲突 |

## 5. 系统架构与目录结构

![系统架构图](docs/figures/fig2-1-architecture.png)

```
smart-dorm-linklab/
├── AppScope/                             # 应用级配置（bundleName: com.tyx.linklab）
├── entry/
│   ├── src/main/ets/
│   │   ├── domain/                       # 领域层：纯 ArkTS，无系统 Kit 依赖，可单测
│   │   │   ├── Models.ets               # 类型、默认规则/场景、元数据、格式化、深拷贝
│   │   │   ├── RuleEngine.ets           # 条件求值、校验、runEngine、findRuleConflicts
│   │   │   └── StateCodec.ets           # serializeState / parseState（解析+校验+降级）
│   │   ├── data/StateRepository.ets     # Preferences 持久化（load/save/clear）
│   │   ├── pages/Index.ets              # 唯一页面：四 Tab + 规则编辑 bindSheet
│   │   └── entryability/EntryAbility.ets
│   ├── src/test/LinkLab.test.ets        # Hypium 本地单元测试（14 条）
│   └── src/ohosTest/                    # 设备测试占位（空套件）
├── scripts/
│   ├── build-and-test.ps1               # 一键 ohpm install + assembleHap + 本地单测
│   ├── capture-screenshots.ps1          # 自动操作模拟器并截取 12 张界面图
│   ├── record-demo.ps1                  # 自动操作 + 设备端抓帧 + ffmpeg 合成演示视频
│   └── push-to-github.ps1               # git init / add / commit / push
├── docs/
│   ├── screenshots/                     # 12 张正式截图（*.jpeg）
│   ├── demo/linklab-demo.mp4            # 演示视频
│   ├── figures/                         # 架构图、流程图及其生成脚本
│   ├── test-results/unit-test-result.txt
│   ├── 需求说明书.md
│   └── 测试说明.md
└── README.md
```

### 典型数据流（以「运行联动引擎」为例）

`dashboard()` 按钮 → `execute(scenarioName, envOverride)` → 克隆 `env` → `runEngine(rules, env, devices, scenarioName, Date.now())` → 返回 `ExecutionLog` → `this.devices = log.devicesAfter`、`this.logs = [log, ...this.logs].slice(0, 20)`、`this.notice = log.summary` → `@State` 驱动页面刷新 → `persist()` → `snapshot()` → `StateRepository.save()` → `Preferences.put('app_state_v1', JSON)` + `flush()`。

## 6. 快速开始

### 6.1 环境要求

| 项 | 版本 |
| --- | --- |
| DevEco Studio | 5.0.13 Release（内置 hvigor / ohpm / node / jbr） |
| HarmonyOS SDK | 5.0.5(17)，`targetSdkVersion` 与 `compatibleSdkVersion` 均为 `5.0.5(17)` |
| 设备 | 模拟器 Huawei_Phone（HarmonyOS 5.0.5）或 API 17 真机 |

> hvigor 要求工程位于**纯 ASCII 路径**（如 `C:\Users\<name>\DevEcoStudioProjects\smart-dorm-linklab`），放在含中文的目录下会报 `Invalid project path`。

### 6.2 在 DevEco Studio 中运行

1. `File → Open` 打开工程根目录，等待 `ohpm install` 与 Sync 完成；
2. 启动模拟器（Device Manager → Huawei_Phone）或连接真机；
3. 选择 `entry` 模块，点击 Run（`entry-default-unsigned.hap` 在模拟器上可直接安装）；
4. 应用启动后进入控制台，点击 `▸ 运行联动引擎` 即可看到联动结果。

### 6.3 命令行构建与测试

```powershell
# 一键完成 ohpm install → assembleHap(debug) → 本地单元测试
powershell -ExecutionPolicy Bypass -File scripts\build-and-test.ps1
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`；测试结果复制到 `docs/test-results/unit-test-result.txt`。

## 7. 自动化脚本

以下脚本均在工程根目录用 PowerShell 执行（Windows PowerShell 5.1 下脚本带 UTF-8 BOM，建议加 `-ExecutionPolicy Bypass`）。

| 脚本 | 作用 | 依赖 | 主要输出 |
| --- | --- | --- | --- |
| `scripts/build-and-test.ps1` | 定位 DevEco Studio 安装目录并设置 `DEVECO_SDK_HOME / NODE_HOME / JAVA_HOME`；执行 `ohpm install --all`、`hvigorw assembleHap`、`hvigorw test -p isLocalTest=true`；断言无 Failure/Error | DevEco Studio、ohpm、hvigor | HAP、`docs/test-results/unit-test-result.txt` |
| `scripts/capture-screenshots.ps1` | 卸载重装应用 → 依次点击/滑动（`uitest uiInput click/swipe`）→ `snapshot_display` 截屏 + `hdc file recv`，并在第 6 步 `aa force-stop` 后重启验证持久化 | 已启动的模拟器/真机、hdc（可传 `-Hdc`、`-Device`、`-Hap`） | `docs/screenshots/01~12-*.jpeg` |
| `scripts/record-demo.ps1` | 重装并启动应用 → 将抓帧脚本 `file send` 到设备后台循环 `snapshot_display`（约 9 fps）→ 主机用 uitest 走完整演示流程 → `tar` 取回帧 → `ffmpeg` 按实际帧率合成 MP4 → 清理临时文件 | 模拟器/真机、设备端 `/bin/tar`、主机 `ffmpeg` 或 `pip install imageio-ffmpeg` | `docs/demo/linklab-demo.mp4` |
| `scripts/push-to-github.ps1` | `git init -b main`（若未初始化）、配置 `user.name/user.email`、`git add -A`、`git commit`、设置 `origin` 并 `git push -u origin main`，支持 `-Message` 自定义提交说明 | git、已配置的 GitHub 凭据（Git Credential Manager） | 远端 `main` 分支 |

> 说明：模拟器镜像不包含 `screenrecord`，因此录屏脚本采用「设备端连续抓帧 + ffmpeg 合成」的等效方案，帧率约 1.6~9 fps，取决于设备端 `snapshot_display` 耗时。

## 8. 单元测试

测试位于 `entry/src/test/LinkLab.test.ets`，全部为**本地单元测试**（`isLocalTest=true`，在主机侧运行，不依赖设备），直接导入领域层纯函数，覆盖正常、边界、异常三类场景：

| 套件 | 用例 | 类型 | 验证点 |
| --- | --- | --- | --- |
| RuleEngine | T01_normal_night_scenario_triggers_and_conflict | 正常 | 夏夜自习：命中 `r-004,r-001,r-002`、3 条规则 5 个动作、1 处冲突、7 条 outcomes、设备最终状态、入参不被修改 |
| RuleEngine | T02_normal_no_rule_matched | 正常 | 24℃/300lx/AQI60/有人：0 命中、summary 含"未命中"、设备不变 |
| RuleEngine | T03_boundary_temperature_threshold_28 | 边界 | 温度阈值：27.9 不中、28 命中、28.1 命中（`>=` 边界） |
| RuleEngine | T04_boundary_two_condition_and_rule | 边界 | 双条件 AND：light=30 且有人才命中；无人或 light=31 均不命中 |
| RuleEngine | T05_conflict_higher_priority_leave_home_overrides | 正常/冲突 | 午后空寝：P100 离家节能覆盖空调/净化器电源请求，2 处冲突，非电源属性仍生效 |
| RuleEngine | T06_conflict_same_priority_larger_id_wins | 边界/冲突 | 同优先级 P60：`rule-b` 先于 `rule-a`（ID 字典序大者优先），且 `findRuleConflicts` 结论一致 |
| RuleEngine | T07_boundary_disabled_rule_is_skipped | 边界 | 停用 r-001 后不再命中，其余规则不受影响 |
| RuleEngine | T08_exception_env_out_of_range | 异常 | 温度 45 / occupied=2 → 抛出包含"温度需在""有人状态"的错误 |
| RuleEngine | T09_exception_rule_validation | 异常 | 空名称、优先级 120、0 条件、非法属性 `light.temperature` 均被 `validateRule` 拒绝 |
| RuleEngine | T10_exception_duplicate_rule_ids | 异常 | 规则 ID 重复 → `validateRules` 报"规则 ID 重复" |
| StateCodec | T11_normal_state_roundtrip | 正常 | 含执行记录的完整状态 `serializeState → parseState` 往返一致（规则数、日志、outcomes、conflicts、设备状态） |
| StateCodec | T12_boundary_empty_storage_returns_defaults | 边界 | 空存档（首次启动）→ `ok=true, restored=false, warning=''`，默认 5 条规则 |
| StateCodec | T13_exception_corrupt_json_falls_back | 异常 | 非法 JSON → `ok=false`、warning 含"解析失败"、回退默认数据 |
| StateCodec | T14_exception_invalid_saved_data_falls_back | 异常 | 温度 999 / version=99 / 优先级 500 → 校验失败回退默认数据并给出具体原因 |

实测结果（`entry/.test/default/intermediates/test/coverage_data/test_result.txt`，已归档 `docs/test-results/unit-test-result.txt`）：

```
Tests run: 14, Failure: 0, Error: 0, Pass: 14, Ignore: 0
```

## 9. 文档

- [docs/需求说明书.md](docs/需求说明书.md)：用户需求、功能范围、数据模型、接口设计、边界与异常、验收标准
- [docs/测试说明.md](docs/测试说明.md)：测试策略、14 条用例明细、运行方式、界面/持久化验证步骤
- 个人报告（Word）：按《个人报告模板》撰写的期末报告随作业提交

## 10. 已知限制与后续计划

- 目前环境数据为模拟值（MOCK ENVIRONMENT），未接入真实传感器；后续可将 `EnvState` 数据源替换为传感器订阅或云端 Mock 接口。
- 规则条件仅支持单指标比较（1~2 个条件 AND），不支持跨指标表达式（如"温度−设定值"）与时间段条件。
- 规则冲突采用"先执行者占用"的确定性策略，后续可扩展"用户自定义冲突策略"与"规则试算（dry-run）对比"。
- 执行记录保存在 Preferences 的 JSON 中并截断为 20 条，数据量增大后可迁移至关系型数据库（`@kit.ArkData` relationalStore）。

## 11. 作者

- 作者：陶雨翔（学号 20230313116，23物联1），GitHub：tyx17050-dotcom（<https://github.com/tyx17050-dotcom>），独立完成
- 课程：鸿蒙高级应用开发工程师认证 · 2026—2027 学年第一学期
