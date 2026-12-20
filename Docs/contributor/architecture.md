# 架构概览

常驻前端负责输入、托盘和维护协调。设置界面和维护任务分别按需启动独立进程。
各模块的状态所有权和依赖图的生成命令见[架构治理记录](../design/architecture-governance.md)。

## 入口与模式分流

`Rabbit.ahk` 是公开启动脚本。它解析参数、释放编译资源并准备 Rime 动态库，然后选择对应的应用对象。

```text
Rabbit.ahk
  -> RabbitEntryOptions.Parse(A_Args)
  -> RabbitCompiledResourcePolicy.ExtractIfCompiled()
  -> RabbitRimeBootstrap.Prepare()
  -> RimeApi(rime_path)
       +-- normal               -> RabbitApplication
       +-- --deployer           -> RabbitDeployerApplication
       +-- --deployer-worker    -> RabbitDeployerWorkerApplication
```

`RabbitEntryOptions` 只识别首个参数中的 `--deployer` 和 `--deployer-worker`，并把其余参数交给对应应用解析。
`--deployer` 提供外部 `deploy`／`sync` 入口。`--deployer-worker` 只由 `RabbitDeploymentCoordinator` 启动。

设置进程有独立的脚本入口 `RabbitSettings.ahk`，由常驻前端中的 `RabbitSettingsHost` 启动。
编译版通过 `Rabbit.exe /script /ErrorStdOut *SETTINGS` 运行同一 EXE 内嵌的设置脚本。
两个入口分别声明依赖，常驻前端无需解析设置页面、编辑对话框和 RimeDepot 下载器的脚本。

`RabbitRimeBootstrap` 的源码模式直接使用 `Lib/librime-ahk/rime.dll`。编译模式会检查 DLL 的文件版本、PE 位数和 API 版本，按顺序尝试程序目录、`LIBRIME_LIB_DIR`、小狼毫安装目录，最后释放内嵌 DLL。修改绑定或编译资源时，应同时查看 `RabbitRimeBootstrapTest.ahk` 和编译资源测试。

## 普通前端生命周期

```text
Rabbit.ahk
  -> RabbitApplication
       -> RabbitSettingsHost
       -> RabbitTrayController
       -> RabbitDeploymentCoordinator
       -> RabbitMaintenanceIpcServer
       -> RabbitFrontendRuntime
            -> RabbitCreateTraits / Rime.setup / initialize
            -> RabbitConfigLoader.Load
            -> CandidateBox
            -> RabbitStatusTip
            -> RabbitInputController
            -> RabbitRuntimeState
            -> RabbitAppearanceController
```

`RabbitApplication.Run()` 解析维护级别并取得应用互斥体，然后创建 `RabbitSettingsHost`、托盘和部署协调器，
再启动一个 `RabbitFrontendRuntime`。运行时负责初始化 Rime、加载 `rabbit`、`default` 及各输入方案配置，
并组装候选窗、输入控制器、运行时状态和外观控制器。维护前可以单独停止输入运行时，完成后再用新配置重建。

首次安装时，前端请求设置进程打开“输入方案与选单”页。完成首次部署后，前端启动输入会话。
日常使用中，托盘里的设置、词典和同步入口都会请求设置进程打开相应页面。

`RabbitAppContext` 保存一次输入运行时的资源。停止运行时时，它依次释放输入热键、定时器、外观消息、候选窗、
状态提示、Rime 会话和 Rime 生命周期，并从常驻托盘解绑。进程退出时，`RabbitApplication` 还会释放 IPC、部署协调器、
设置进程的通信资源、托盘和应用互斥体。新增资源必须有明确的所有者和幂等的 `Dispose()` 路径，不能依赖全局析构顺序。

## 候选窗

候选展示链路可按职责分为：

| 层次 | 主要模块 | 职责 |
| --- | --- | --- |
| 输入与数据 | `RabbitInput.ahk`、`RabbitCandidatePresentation.ahk` | 从 Rime 获取预编辑、候选、注释和选中状态，并处理提交、翻页和焦点变化 |
| 视口与布局 | `RabbitCandidateViewport.ahk`、`RabbitCandidateBox.ahk` | 计算页范围、“纵向堆叠”／“横向流式”／“竖排文字”布局、浮动预编辑和动画 |
| 绘制与窗口 | `RabbitDirect2D.ahk`、`RabbitLayeredWindow.ahk`、`RabbitShadowSurface.ahk` | 创建字体和绘制资源，合成位图并更新不激活的分层窗口 |

输入模块只产生候选展示所需的数据，候选后端负责布局、绘制、定位和命中测试。

同一进程内的 `RabbitDirect2D` 实例共享一个 `ID2D1Factory`。最后一个实例释放时，工厂池清除引用。
每个渲染器独立持有绘制目标、画刷和位图。

切换设置页面时，`RabbitAppearancePreview.Hide()` 隐藏预览以便复用。
关闭设置窗口时，`Dispose()` 显式释放预览候选窗及浮动预编辑窗，取消定时器并解除绑定回调对窗口的引用。

## 配置与状态

`RabbitConfigLoader` 从 Rime 读取前端配置、默认按键和各方案按键，生成 `RabbitConfigSnapshot` 与 `RabbitUIStyleSnapshot`。普通运行时控制器读取快照，不应在输入回调中随意修改共享配置对象。Windows 主题变化由 `RabbitAppearanceController` 重新读取样式并更新候选窗和状态提示。

设置进程通过 Rime Levers 的自定义设置接口读写用户配置。每页只提交自己负责的变更，
`RabbitDeploymentPlan` 汇总 `rabbit.yaml`、`default.yaml`、单个方案和完整工作区等部署范围。
维护前，设置进程释放后端配置句柄，常驻进程的 `RabbitDeploymentCoordinator` 停止输入运行时并启动隔离 worker。
维护完成后，常驻进程重建输入运行时并通知仍然打开的设置窗口刷新。

## 设置与维护进程

`RabbitSettingsApplication` 在设置进程中单独初始化 librime，供配置模型使用，不创建输入会话。
`RabbitSettingsController` 持有设置窗口。`RabbitSettingsHost` 复用已运行的设置进程，再次打开时激活已有窗口并切换页面。
维护期间窗口保留 HWND 和草稿，运行时恢复后重新绑定后端模型。关闭窗口后，设置进程退出。

`RabbitSettingsChannel` 通过 `WM_COPYDATA` 在前端和设置进程各自的通信窗口之间传递消息。
双方核对进程 ID、窗口句柄和本次启动的令牌。设置进程还会通知前端快捷键录制状态和界面语言变化。
外部部署和同步命令继续使用 `RabbitMaintenanceIpcServer`。

### 设置页的并行开发边界

按业务页面分配工作。每页在自己的模块内创建控件、维护草稿、注册主题并处理事件。`RabbitSettingsWindow` 负责导航、首次安装、保存顺序、子窗口互斥和维护恢复。页面通过注入的工作流获取模型。跨页数据由窗口协调，例如外观预览需要候选标签时，窗口优先读取行为页草稿，必要时才通过工作流轻量读取。

| 修改范围 | 控件和草稿 | 数据与业务规则 |
| --- | --- | --- |
| 配色、排版与预览 | `RabbitAppearanceSettingsPage` | `UIStyleSettings`、`RabbitUIStyleSnapshot`、`RabbitColorScheme` |
| 输入方案、切换菜单与方案编辑 | `RabbitSwitcherSettingsPage` | `RabbitSwitcherSettingsModel`、`RabbitSchemaSettingsModel` |
| 下载器连接选项 | `RabbitRimeDepotSettingsTab` | `RabbitRimeDepotSettings`。独立下载窗口通过已接受的快照读取配置 |
| 按键、候选菜单与识别规则 | `RabbitBehaviorSettingsPage` | `RabbitBehaviorSettingsModel` 和对应字段类型 |
| 按应用设置默认输入状态和剪贴板上屏阈值 | `RabbitApplicationSettingsPage` | `RabbitApplicationSettingsModel`、`RabbitApplicationRules` |
| 用户词典操作 | `RabbitDictionarySettingsPage` | `RabbitDictionarySettingsModel`。通过维护任务执行，独立于设置保存 |

`ApplyAllPendingSettings` 先检查所有待保存模型。页面的 `PrepareSave` 返回本批要写入的值并声明部署范围。窗口按导航顺序调用 `Save`，最后写入下载选项，汇总为一次部署。`AcceptSave` 清除本批草稿，返回值表示同步宿主是否还要调用 `Reload`。异步宿主提交成功后保留待激活计划，维护完成时重新绑定模型。跨文件写入无法原子回滚，写入失败时必须保留草稿以便重试。

`RabbitModelSettingsPage` 负责绑定和释放通用后端模型。维护前只解绑模型，恢复时重新绑定有草稿的页面并加载当前页。没有未保存修改的后台页面等下次选中再加载。外观页额外保留配色增删补丁和当前选择。下载器有独立草稿，不能阻止同页方案列表更新。

改动页面边界后运行 `python scripts/check_architecture.py` 和 `python -m unittest discover -s tests -p test_architecture.py`。组件测试覆盖正常保存、首次安装、模型重绑与重试，真实配置兼容性由 `RabbitSettingsPersistenceTests.ahk` 验证。

### 维护入口

| 入口 | 工作流 |
| --- | --- |
| 设置窗口 | 通过 `RabbitSettingsChannel` 向常驻前端提交部署、同步或词典操作 |
| `--deployer-worker deploy` | 按序列化的 `RabbitDeploymentPlan` 在隔离 Rime 生命周期中部署 |
| `--deployer-worker sync` | 在隔离 Rime 生命周期中同步用户资料 |
| `--deployer-worker dictionary` | 执行备份、恢复、导入或导出词典 |
| `--deployer deploy`／`sync` | 通过 IPC 优先委托常驻前端；没有常驻端点时独立执行维护 |

worker 由 `RabbitDeployerWorkerApplication` 和 `RabbitMaintenanceWorkflow` 执行，不创建现代设置 GUI 或普通托盘。
协调器通过进程句柄轮询完成状态；worker 退出后，无论操作成功与否都尝试恢复输入运行时。外部 `deploy`／`sync`
使用带请求 ID、随机令牌和发送者 PID 校验的 `RabbitMaintenanceIpcServer`，避免与活动前端并发初始化 Rime。
没有常驻前端时，`RabbitDeployerApplication` 独立执行部署或同步。

## 模块边界与扩展方式

按功能查找代码时可从以下入口开始：

| 功能 | 入口模块 | 相关实现 |
| --- | --- | --- |
| 启动与退出 | `Rabbit.ahk`、`RabbitApplication.ahk`、`RabbitFrontendRuntime.ahk` | 参数、互斥体、可重启输入运行时和退出清理 |
| 输入处理 | `RabbitInput.ahk` | 热键、焦点监视、密码框绕过、提交和候选更新 |
| 托盘与状态 | `RabbitTrayMenu.ahk`、`RabbitRuntimeState.ahk`、`RabbitStatusTip.ahk` | 菜单、状态标签、维护提示和状态窗口 |
| 设置进程与通信 | `RabbitSettingsHost.ahk`、`RabbitSettingsChannel.ahk`、`RabbitSettingsApplication.ahk` | 启动、复用、消息传递和退出 |
| 设置与部署 | `RabbitSettingsController.ahk`、`RabbitDeploymentCoordinator.ahk`、`RabbitMaintenanceWorkflow.ahk` | 设置窗口、Levers、自定义配置、部署计划和 worker 协调 |
| 跨进程维护 | `RabbitMaintenanceIpc.ahk`、`RabbitDeployerWorkerApplication.ahk` | 外部请求、worker 参数、隔离维护和结果回传 |
| Rime 与资源 | `RabbitRimeBootstrap.ahk`、`RabbitCompiledResourcePolicy.ahk` | DLL 选择、编译资源释放和版本标记 |
| 外观与绘制 | `RabbitUIStyle*.ahk`、`RabbitDirect2D.ahk`、`RabbitFontSpec.ahk` | 样式快照、配色、字体、DPI 和绘制资源 |

每个模块必须声明直接 `#Include` 依赖，不要依赖入口脚本的包含顺序。实质性的新类单独放置文件；跨模块协作优先通过构造函数传递 Rime、模型或窗口依赖，避免新增隐式全局状态。涉及配置字段时，沿着“源配置／快照／设置读写／部署计划／测试／文档”整条链路检查；涉及资源时，确认异常、取消、重复打开和退出路径都能释放资源。

更细的所有权、生命周期和缺陷记录见[运行时架构重构记录](../design/runtime-architecture-refactoring.md)。
控制面板和部署边界的设计与实施记录见[控制面板与部署运行时重构](../design/control-panel-runtime-refactoring.md)。
这些记录描述实现过程或设计计划，不是面向普通用户的 API 承诺。
