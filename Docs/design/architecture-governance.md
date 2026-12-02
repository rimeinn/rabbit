# 架构治理记录

本次审计从 `50a01e6` 开始，范围包括第一方 AHK、默认配置、翻译、测试入口、文档和构建脚本。历史方案中的 Windows 7、旧候选后端和 plum 已由后续提交移除。当前运行目标是 Windows 10 及以上，CI 使用 AutoHotkey v2.0.33。实现入口和进程时序见[架构概览](../contributor/architecture.md)。

## 依赖地图

在已初始化两个子模块的仓库根目录运行以下命令。检查器扫描入口和 `Lib` 根目录全部 AHK 源文件，检查模块命名、显式包含、重复符号所有者和循环。`--dot` 输出同一份文件图，箭头从使用方指向提供方。

```powershell
python scripts/check_architecture.py
New-Item -ItemType Directory -Force dist | Out-Null
python scripts/check_architecture.py --dot | Set-Content -Encoding utf8 dist/rabbit-dependencies.dot
```

图在第三方包含处终止。它识别普通源码中的直接 `#Include` 和项目命名的静态符号，不展开动态属性、运行时注入、Ahk2Exe 的条件资源或子模块内部调用。下面记录跨进程及动态连接，它们无法用包含关系表达。

| 写入侧 | 数据或调用 | 接收侧与生效点 |
| --- | --- | --- |
| Windows 热键、焦点与 UI Automation | 键事件、目标分类、密码绕过 | `RabbitInputController` 调用 Rime 并记录已回放的按下事件。`RabbitInputSuspension` 负责手动暂停、密码绕过和暂停过渡时尚欠的释放事件 |
| Rime 会话 | 上下文、候选、翻页与提交 | `RabbitCandidateViewport` / `RabbitCandidatePresentation` 形成展示数据；`CandidateBox` 布局绘制 |
| 设置窗口及子编辑器 | 草稿、局部配置、重置标记 | 模型通过 Levers 保存；行为和切换器模型计算自身差异，外观页面指定配置范围，窗口汇总 `RabbitDeploymentPlan` |
| 常驻设置、托盘或外部 deploy/sync | 维护请求、部署范围 | `RabbitDeploymentCoordinator` 暂停输入、启动 worker、根据进程状态恢复运行时并通知窗口 |
| 外部命令行 | 版本化 IPC 载荷、请求 ID、令牌、发送窗口 | `RabbitMaintenanceIpcServer` 核实消息并答复；独立运行的部署器可以在没有常驻端点时执行维护 |
| RimeDepot 设置与任务回调 | 索引、安装来源、目录、代理、任务结果 | `RabbitRimeDepotSettings` 负责 Rabbit 持久化，固定版本的 `RimeDepotService` 执行异步操作 |
| 配置或系统外观变化 | 样式快照、有效配色、语言目录修订号 | 外观控制器更新运行时窗口；设置控制器处理需要重建窗口的语言变化 |

## 状态与变更所有权

| 概念 | 权威位置与生命周期 | 修改时的契约 |
| --- | --- | --- |
| 程序模式、参数及版本 | `Rabbit.ahk` 负责分流；`RabbitCommandLine` 解析参数；构建阶段写入 `RABBIT_VERSION` | 源码版和编译版共享模式；对外入口为常驻、部署和同步，worker 参数为内部契约 |
| 常驻资源 | `RabbitApplication` 持有应用 mutex、托盘、设置控制器、协调器、IPC server | 输入运行时可重启，常驻设置保留原 HWND、草稿和页面 |
| 单次输入会话 | `RabbitFrontendRuntime` 组装、`RabbitAppContext` 释放热键、定时器、外观、候选和状态提示、会话及 Rime | 部分初始化、重复释放和下游失败均有清理契约 |
| 输入、焦点与按键表 | `RabbitInputHotkeys` 汇总声明，`KeyDef` 持有键码索引，`RabbitInputTarget` 负责窗口/UIA 识别，`RabbitPasswordField` 识别密码输入 | 各 owner 持有自己注册的 hotkey、回调和窗口探测缓存；按键处理依赖传入的会话和目标 |
| 进程输入模式与托盘 | `RabbitApplicationAsciiRules` 读取应用规则，`RabbitConfigSnapshot` 持有预设，`RabbitRuntimeState` 记忆本次运行访问过的进程及手动选择 | 定时更新只在显示的进程或模式变化时刷新托盘；方案、语言和维护完成也可独立触发刷新 |
| 候选呈现、几何、原生资源 | `CandidateBox` 持有当前帧，`RabbitFloatingPreedit` 持有独立窗口，`RabbitDirect2D`、`RabbitLayeredWindow`、`RabbitShadowSurface` 与 `RabbitShadowRenderer` 拥有各自资源 | `RabbitPopupPlacement` 提供开始菜单锚点。画刷、位图随渲染目标释放，字体格式及工厂可跨目标复用 |
| 前端默认值与用户配置 | 打包的 `schemas/rabbit.yaml`、方案声明 `schemas/schema.rabbit-fallback.ini`；`RabbitConfigLoader` 读合并配置，设置模型经 Levers 写用户补丁 | `Data` 是构建输入的副本。默认、用户、已部署配置有不同生效时间；不得覆盖未知用户字段 |
| 结构化值与补丁 | `RabbitConfigValue` 负责配置树复制、严格比较、字符串列表、序列化和临时 config 句柄；`RabbitConfigPatch` 扫描已有用户补丁并清理子树或方案列表增量 | 关闭迭代器和配置句柄后才暂存删除。按键绑定及切换器仍按新旧列表长度清理已知索引 |
| 设置窗口与设计规范 | `RabbitSettingsController` 持有顶层窗口；`RabbitSettingsWindow` 及页面持有控件和草稿；`RabbitWindowThemeController` 持有 HWND 角色、画刷和窗口消息订阅 | 字体、配色、预览、方案和词典有独立模型。深色 ListView 的替代标题与原列表对齐 |
| 翻译 | `Locales/zh-CN.ini` 产生内置目录；`RabbitLocaleCatalog` 解析语法；`RabbitI18n` 持有当前语言、回退、诊断和修订号 | 生成器可从空产物开始；已部署翻译可以缺项，语言选择器只读取目录元数据 |
| 互斥与错误恢复 | `RabbitNamedMutex` 管理 Win32 句柄和占用状态；应用、部署上下文分别拥有其锁；协调器管理 worker 句柄、定时器及恢复状态 | 外部 deploy 与 sync 保持原互斥名称和 IPC 语义；正常完成和 worker 失败都尝试恢复 |
| 目录、文件与 DLL | `RabbitCommon` 解析便携标记或 HKCU 用户目录；`RabbitRimeBootstrap` 检查 DLL 候选；`RabbitCompiledResourcePolicy` 在提取成功后发布版本标记 | `LIBRIME_LIB_DIR`、位数、DLL/API 版本和回退顺序有既有测试；嵌入内容来自编译清单 |
| 诊断与权限 | Rabbit 日志在 `RabbitCommon` 按位置限频；翻译诊断由 `RabbitI18n` 维护；原生 Rime 日志由 traits 设置目录 | 程序依赖当前 Windows 用户的文件、注册表和桌面访问权。IPC 协议校验与操作系统授权分开，无独立帐号系统 |
| 外部代码 | `Lib/librime-ahk`、`Lib/RimeDepot` 为固定 Git 子模块；`Direct2D`、`GetCaretPosEx` 是带来源记录的维护副本 | 修改 Rabbit 适配器时使用已锁定的 API；上游升级另行验证 |
| 工具链 | `RabbitTestPlan` 发现套件，`RabbitTestRunner` 隔离进程、收集用例和报告，`RabbitTestCommon` 负责测试异常；工作流和资源清单描述发布输入 | 文件图以源码生成；编译资源、运行数据和可执行文件均为生成产物 |

## 决策与已完成批次

| 决策或提交 | 删除或迁移 | 验证依据 |
| --- | --- | --- |
| `b8a77ad`、`f7de5fc` | 行为模型、按键编辑、窗口草稿和配色复制使用同一配置值实现 | 嵌套数组、数字字符串、换行和修改后的独立副本 |
| `6738c16` | 将单调用方的退出函数归回上下文，移除已由应用持有的虚设 mutex 参数 | 部分初始化、释放顺序、二次调用、注入错误、无清理资源的候选或提示 |
| `7fe90ca` | 集中命名 mutex 的成功、忙、失败及句柄关闭，使用进程专属测试锁 | 同名占用、不同锁并行、占用后重试、同名异类内核对象、worker 已持锁的词典操作 |
| `d08d98d`、`c4f2c23` | 移除输入控制器对五个具体模块的包含；进程模式按需读快照 | 独立加载输入测试，焦点、快捷键、首次默认、大小写、显式 false、手动覆盖与切回 |
| `eea166e` | 补全源码直连依赖，将模块图检查和反例接入应用 CI | 传递引用、顶层函数调用、重复所有者、缺文件、相对路径环、注释和字符串 |
| `feb1485` | 将未按约定命名的一方文件也纳入依赖图并报告命名错误 | 经异名模块形成环的反例；生成文件及固定子模块边界 |
| `bfa1302` | 运行时与无产物的生成器共用目录语法；保留按源文件顺序输出 | 681 条生成内容逐字节一致，空目录、重复键、未知转义的失败路径 |
| `de84a4c`、`9aeaa43` | 同时迁移默认/方案补丁清理和临时 Levers 值写入；Switcher 保留现有标量编码 | 子树边界、列表操作、邻近键、错误后重试、句柄释放，真实 librime 持久化 |
| `f9a8a0c`、`032ed71` | 运行时与设置共用应用 ASCII 规则，四个配置读取点共用有序字符串列表 | 既有进程名空白和大小写、缺值、显式 false、列表顺序与 iterator 释放 |
| `055725d` | `UIStyleSettings.STYLE_FIELDS` 统一 34 个可写样式字段的名称、路径、原生类型和顺序 | 继承属性、草稿读取时机、忽略额外字段、显式零、空字符串、写失败和重试 |
| `b7dbbc4` | 候选窗口和状态提示共享开始菜单锚点，真实 HWND 的窗口边界测试归入组件套件 | 可用/不可用表面、caret 探测次数、合成矩形与备用位置 |
| `318799d` | RimeDepot 窗口和索引操作经 settings 适配器生成服务选项 | 索引请求禁用 Git，安装保留用户偏好，目录及缺失 INI 标记契约保持 |
| `69a0b02`、`95ce9ee` | 集成套件按测试命名发现入口，保留子进程 helper 的原路径；测试活动状态只由回调深度决定 | 计划中只含四个集成测试；嵌套失败和非对象异常均可报告 |
| `c1a4920` | IPC 保存最近 128 次首次请求的原响应，避免按键排序淘汰刚到的请求 | 无窗口探针覆盖超容量、重复 ID、大小写以及 busy/invalid 原响应 |
| `e6b7988` | 两种源码包共用一份分发文件列表，完整包在列表前加入 Data | 源码包 21 条、完整包 22 条 glob 按相同顺序展开，逐字符等于基线 |
| `82b2040` | 测试日志遇短时共享冲突时重试；持续不可写会报告原记录并让进程失败 | 复现中间 PASS 静默丢失；修复后 x86 和 x64 各 1000 条连续记录逐行一致 |

## 验收记录

2026-12-02 在 Windows build 26200 上使用 CI 固定的 AutoHotkey v2.0.33。测试目录、数据和涉及的命名锁均与日常实例隔离。

| 检查 | 结果与范围 |
| --- | --- |
| 模块边界 | 84 个第一方文件，311 条直接包含，另有 6 个外部包含端点。显式包含图无环，6 个检查器回归通过 |
| 单元测试 | x86 和 x64 各 39 个独立脚本、各 242 个命名用例；逐项核对报告，无遗漏或重复 |
| 入口加载 | 两种位数各通过 165 个入口、源码模块和测试脚本的 `/Validate`。全警告模式记录了局部名与全局名重名，应用入口的四条来自固定版本 RimeDepot |
| 配置兼容 | 用真实 librime 在临时用户目录通过四项持久化集成，覆盖连续保存、切换器选项、方案列表和通用 manifest 回退 |
| 生命周期 | AHK x64、librime 1.17.0、两把 PID 命名锁；真实部署并两次建立 stroke 会话，局部重新部署后第二会话读到新的 ASCII 规则。窗口、焦点、托盘和异步子进程使用替身 |
| 文档与分发 | MkDocs 严格构建通过，两个源码上传清单与旧版本展开结果一致。依赖图的 DOT 与 SVG 可从同一份源码生成 |

## 保留的契约与优化任务池

| 状态 | 发现与取舍 | 进入下一批的条件 |
| --- | --- | --- |
| 保留差异 | 运行时配色解析和配色编辑器的输入范围不同。数值 `0x20112233` 在两者分别得到 `ff112233` 和 `20112233`；超长颜色、带外侧空格的字符串也有不同结果 | 若统一用户可见格式，先决定旧配置和编辑器的兼容策略 |
| 保留差异 | 输入帧相等检查、流式滚动所需上一帧像素、浮动预编辑字号校准及每个 render target 的阴影缓存拥有不同生命周期 | 改绘制策略前比较候选布局、像素和实际设备资源重建 |
| 保留差异 | worker 启动器负责生成参数；worker 入口独立验证收到的参数。索引元数据发现允许不完整目录，运行时目录解析则有严格语法 | 协议、元数据或索引格式变更时同时测试两个方向 |
| 待可视验收 | 设置主窗口的控件创建、草稿和异步维护仍集中在大文件，直接按行数拆分会将 HWND、回调和 model 生命周期分散 | 以一项可独立保存和恢复的页面为单位；覆盖深色标题、DPI、语言重载、维护前后 HWND 与未保存草稿 |
| 待联合隔离 | 原有跨进程维护/孤儿 worker 场景使用真实端点、进程和桌面交互 | 同时隔离应用锁、部署锁、IPC、工作目录及 Rime 用户目录，确保子进程也有可观察的异常边界 |
| 待发布环境 | 源码包、完整包及编译版分发契约分别由上传清单和编译 manifest 定义；CI 的 release/nightly 发布策略独立于单测作业 | Windows x86/x64 编译及 GitHub artifact 下载校验；发布门禁或签名策略改变需单独决定 |
