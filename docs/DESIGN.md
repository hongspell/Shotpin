# Shotpin 设计文档

> 一个轻量的 macOS 截图 / 录 GIF / 录视频工具，交互对标 Snipaste。本地使用，开源发布到 GitHub。
>
> 本文档是开发的唯一依据。实现时按「里程碑」一节的顺序推进，每个里程碑完成并通过验收后再进入下一个。

## 1. 目标与非目标

### 目标

- 截图：冻结屏幕、框选或自动识别窗口、标注、复制 / 保存 / 贴图。
- 贴图：把截图或剪贴板图片钉在屏幕最上层。
- 录 GIF、录视频：复用截图的选区流程，对选定区域录制。
- 交互、快捷键逻辑与 Snipaste 一致：一个热键进入，键盘可完成全部操作。
- 轻：空闲时内存 < 30MB、CPU 为 0；安装包 < 10MB。
- 稳：多显示器、不同缩放比、全屏 app、Spaces 下行为一致。

### 非目标（不做）

- 滚动长截图、OCR、翻译、云上传、图床、账号体系。
- 视频剪辑、录制后的编辑器。
- 上架 Mac App Store、沙盒。
- 任何网络请求（自动更新除外，且为可选的后期功能）。

## 2. 技术约束

| 项 | 决定 |
|---|---|
| 语言 | Swift 5.9+，开启 strict concurrency 检查 |
| UI | AppKit 为主；仅设置页使用 SwiftUI |
| 形态 | 菜单栏 app，`LSUIElement = true`，无 Dock 图标、无主窗口 |
| 最低系统 | macOS 14.0 |
| 架构 | Apple Silicon + Intel（Universal） |
| 截屏 / 录屏 | ScreenCaptureKit。禁止使用 `CGWindowListCreateImage`、`CGDisplayStream` 等已废弃接口 |
| 视频编码 | `SCStream` 输出帧 + `AVAssetWriter`，H.264 硬件编码，容器 mp4 |
| GIF 编码 | ImageIO（`CGImageDestination`） |
| 全局快捷键 | [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)（SPM，MIT） |
| 工程管理 | [XcodeGen](https://github.com/yonaskolb/XcodeGen)，`project.yml` 入库，`.xcodeproj` 不入库 |
| 第三方依赖 | 仅 KeyboardShortcuts。新增任何依赖前必须先说明理由 |
| 沙盒 | 关闭。Hardened Runtime 开启 |
| 许可证 | MIT |

基本信息：

- App 名称：`Shotpin`
- Bundle ID：`io.github.<github用户名>.shotpin`（建工程时向用户确认用户名）
- 所需系统权限：屏幕录制（必需）；麦克风（仅在用户开启「录制麦克风」时申请）。不申请辅助功能权限。

> 实现提示：本文档中的系统 API 名称凭经验给出，实现时以本机 SDK 的实际声明为准；若某 API 在 macOS 14 上不可用，使用 `if #available` 分支并保留 macOS 14 的可用路径。

## 3. 交互规格

### 3.1 总流程

三个功能共用同一个选区流程，仅在选区确定后的行为不同。

```
Idle
 │ 热键（截图 / 录GIF / 录视频）
 ▼
Selecting      冻结屏幕，显示遮罩，鼠标悬停自动高亮窗口
 │ 单击高亮窗口 或 拖拽框选
 ▼
Adjusting      选区可移动 / 缩放，显示工具栏
 ├─ 截图模式 ──▶ Annotating ──▶ 复制 / 保存 / 贴图 ──▶ Idle
 └─ 录制模式 ──▶ Recording ──▶ 停止 ──▶ Encoding ──▶ 保存 ──▶ Idle

任意状态按 Esc：Annotating 中有选中的标注则取消选中；否则直接回到 Idle。
Recording 状态下 Esc 无效（防误触），只能用停止热键或停止按钮。
```

同一时刻只允许一个流程：非 Idle 状态下再次按任意捕获热键，忽略（Recording 状态下按对应录制热键 = 停止）。

### 3.2 Selecting（选区）

- 触发后，先对每块显示器各截取一帧，然后在每块显示器上显示一个无边框全屏窗口，内容为该帧（即「冻结」效果），其上覆盖 40% 黑色遮罩。
- 鼠标移动时，高亮光标下最上层的窗口区域（去掉遮罩 + 2px 蓝色描边）。光标不在任何窗口上时高亮整块显示器。
- 单击：以当前高亮区域作为选区。
- 按下并拖动超过 3pt：进入自由框选，松开后确定选区。
- 光标旁显示放大镜：放大 8 倍、显示中心十字线、当前像素坐标、当前像素色值（HEX）。放大镜靠近屏幕边缘时自动翻转到另一侧。
- 选区不能跨显示器：选区被限制在起始点所在的显示器内。

### 3.3 Adjusting（调整）

- 选区有 8 个控制点可缩放；选区内部拖动可移动；选区外重新拖动 = 重新框选。
- 选区左上角显示尺寸标签 `宽 × 高`（单位 px，为实际输出像素）。
- 选区下方显示工具栏（空间不足时显示在上方或选区内部）。
- 截图模式工具栏：矩形、椭圆、箭头、画笔、文字、马赛克、序号 ｜ 撤销、重做 ｜ 贴图、保存、复制（完成）、取消。
- 录制模式工具栏：系统声音开关、麦克风开关（仅视频）、帧率显示 ｜ 开始录制、取消。

### 3.4 Annotating（标注，仅截图）

- 点击任一标注工具即进入标注状态；进入后选区不可再移动 / 缩放。
- 每个工具支持颜色（6 个预设色）与粗细（3 档）。选中工具后在工具栏下方出现二级栏。
- 已画的标注可点击选中、拖动、按 Delete 删除。
- 文字：点击处出现输入框，Enter 换行，点击其他位置或 `⌘Enter` 提交。
- 马赛克：拖出矩形区域，对冻结图的该区域做像素化（块大小 = 粗细档位 × 6px）。
- 序号：每次点击放置一个递增的圆形数字标记。
- 撤销 / 重做覆盖所有标注操作（新增、移动、删除、改属性）。

### 3.5 输出

| 操作 | 结果 |
|---|---|
| 复制（Enter / 双击选区 / 点击「复制」） | 选区图像（含标注）写入剪贴板，回到 Idle |
| 保存（`⌘S`） | 直接写入默认保存目录，不弹对话框；按住 `⌥` 点击保存按钮则弹出保存面板 |
| 贴图（`⌘T`） | 在选区原位置创建贴图窗口，回到 Idle |

- 图片格式 PNG。Retina 屏按物理像素输出，并写入正确的 DPI 元数据。
- 文件名：`Shotpin_yyyy-MM-dd_HH.mm.ss.png`（视频 `.mp4`，动图 `.gif`）。
- 默认保存目录：`~/Pictures/Shotpin`（录制为 `~/Movies/Shotpin`），不存在则创建，可在设置中修改。

### 3.6 贴图窗口

- 无标题栏、带 1px 浅色边框与阴影的浮动面板，始终置顶，所有 Space 可见。
- 拖动移动；滚轮缩放（10%–500%，以光标为中心）；`⌘ + 滚轮` 调透明度（20%–100%）。
- 双击或聚焦时按 `Esc`：关闭。
- 右键菜单：复制、保存到文件、还原 100%、关闭、关闭全部贴图。
- 贴图热键（默认 `⌥S`）：把剪贴板中的图片贴到屏幕中央；剪贴板里是文本则渲染为图片后贴出；剪贴板无可用内容则无动作。
- 贴图数量不设上限；退出 app 时不恢复。

### 3.7 录制

- 开始录制后：Overlay 窗口全部关闭，屏幕恢复为实时画面；在选区外侧画 2px 红色虚线边框；边框右下角外侧显示控制条（红点、计时 `mm:ss`、停止按钮）。
- 边框窗口与控制条窗口必须从录制内容中排除。边框窗口忽略鼠标事件（点击穿透）。
- 菜单栏图标在录制期间变为红色停止图标，点击 = 停止。
- 停止方式：再次按该录制热键、点击控制条停止按钮、点击菜单栏图标。
- 停止后：
  - 视频：收尾写入 mp4，保存到默认目录，发一条系统通知（点击在 Finder 中显示）。
  - GIF：先显示一个小的进度窗口进行转码，完成后保存到默认目录并同时把文件写入剪贴板，发通知。
- 视频参数：默认 30fps（可选 60），H.264，码率按 `宽 × 高 × fps × 0.1` bps 估算；可选录制系统声音、麦克风（AAC）。显示鼠标指针。
- GIF 参数：默认 12fps（可选 8 / 15），无声音，最长 60 秒（到时自动停止）；输出宽度超过 960px 时等比缩小到 960px（可在设置中调整上限）。

### 3.8 快捷键

全局热键（可在设置中修改，允许清空）：

| 默认键 | 功能 |
|---|---|
| `⌥A` | 截图 |
| `⌥S` | 贴图（剪贴板 → 屏幕） |
| `⌥G` | 录 GIF（录制中 = 停止） |
| `⌥V` | 录视频（录制中 = 停止） |

说明：Mac 默认把 F 键作为媒体键，首次启动的引导页需提示用户，可在设置中改为其他组合键。

Overlay 内按键（固定，不可改）：

| 键 | 功能 |
|---|---|
| `Esc` | 取消 / 退一步 |
| `Enter`、双击选区 | 截图模式：复制并退出；录制模式：开始录制 |
| `⌘S` | 保存 |
| `⌘T` | 贴图 |
| `⌘C` | 同 Enter |
| `⌘Z` / `⌘Y` | 撤销 / 重做 |
| `← ↑ → ↓` | Selecting：光标移动 1px；Adjusting：选区整体移动 1px |
| `⇧ + 方向键` | Adjusting：选区对应方向的边向外扩 1px |
| `⌥ + 方向键` | Adjusting：选区对应方向的边向内缩 1px |
| `C` | Selecting：复制光标处色值（HEX）到剪贴板并退出 |
| `⇧`（拖拽时按住） | 框选锁定正方形；箭头 / 直线锁定 45° |
| `Delete` | 删除选中的标注 |

### 3.9 菜单栏菜单

```
截图                ⌥A
贴图                ⌥S
录制 GIF            ⌥G
录制视频            ⌥V
──────────
打开截图目录
打开录制目录
关闭全部贴图
──────────
设置…               ⌘,
退出 Shotpin        ⌘Q
```

### 3.10 设置页

- 通用：登录时启动、默认保存目录（图片 / 录制）、截图后是否同时自动保存文件。
- 快捷键：四个全局热键。
- 录制：视频帧率、GIF 帧率、GIF 最大宽度、是否显示鼠标指针。
- 关于：版本号、GitHub 链接。

配置存 `UserDefaults`，集中在一个 `Settings` 类型中，不散落字符串 key。

### 3.11 权限引导

- 启动时检查屏幕录制权限。未授权：显示引导窗口，说明用途，提供「打开系统设置」按钮；授权后提示需要重启 app，并提供「重新启动」按钮。
- 未授权时按任意捕获热键：弹出同一个引导窗口，不进入 Overlay。
- 麦克风权限：首次打开「麦克风」开关时再申请；被拒绝则开关自动关闭并提示。

## 4. 架构

### 4.1 目录结构

```
Shotpin/
├── project.yml                 XcodeGen 配置
├── README.md
├── LICENSE
├── .gitignore
├── docs/
│   └── DESIGN.md               本文档
├── Shotpin/
│   ├── App/
│   │   ├── main.swift / AppDelegate.swift
│   │   ├── StatusBarController.swift
│   │   ├── HotkeyManager.swift
│   │   └── CaptureCoordinator.swift      全局状态机
│   ├── Capture/
│   │   ├── ScreenCapturer.swift          单帧截图
│   │   ├── WindowDetector.swift          窗口 frame 列表与命中测试
│   │   └── PermissionManager.swift
│   ├── Overlay/
│   │   ├── OverlayWindow.swift           每块显示器一个
│   │   ├── OverlayView.swift             冻结图、遮罩、选区绘制与鼠标键盘事件
│   │   ├── SelectionModel.swift          选区几何、控制点、约束
│   │   ├── MagnifierView.swift
│   │   └── ToolbarView.swift
│   ├── Annotate/
│   │   ├── Annotation.swift              标注数据模型（协议 + 各类型）
│   │   ├── AnnotationRenderer.swift      Core Graphics 绘制
│   │   ├── AnnotationController.swift    工具状态、命中测试、编辑
│   │   └── UndoStack.swift
│   ├── Pin/
│   │   ├── PinWindow.swift
│   │   └── PinManager.swift
│   ├── Record/
│   │   ├── RecordSession.swift           SCStream 生命周期
│   │   ├── VideoWriter.swift             AVAssetWriter 封装
│   │   ├── GifEncoder.swift              mp4 → gif
│   │   ├── RecordFrameWindow.swift       录制边框
│   │   └── RecordHUD.swift               计时与停止控制条
│   ├── Output/
│   │   ├── ClipboardWriter.swift
│   │   ├── FileSaver.swift
│   │   └── Notifier.swift
│   ├── Settings/
│   │   ├── Settings.swift
│   │   └── SettingsView.swift
│   ├── Support/                          几何、屏幕坐标换算等小工具
│   └── Resources/
│       ├── Assets.xcassets
│       ├── Info.plist
│       └── Shotpin.entitlements
└── ShotpinTests/                         纯逻辑单元测试
```

### 4.2 模块职责与依赖规则

- `CaptureCoordinator` 是唯一的状态持有者（`@MainActor`），状态为枚举：`idle / selecting / adjusting / annotating / recording / encoding`，并携带模式（`screenshot / gif / video`）。所有状态迁移都经过它的一个方法，非法迁移直接忽略并记录日志。
- `Overlay`、`Record`、`Pin`、`Output` 之间不互相引用，只通过 `CaptureCoordinator` 协作（回调或 delegate）。
- `Annotate` 只依赖 Core Graphics，不依赖 Overlay 的视图类型，便于单测。
- 所有 UI 在主线程；截图、编码、文件写入在后台，用 Swift Concurrency（`async/await`、`actor`），不直接使用 GCD 队列，`SCStreamOutput` 的回调队列除外。

### 4.3 关键实现要点

**冻结截图**

- 用 `SCShareableContent` 获取显示器列表，对每块显示器用 `SCContentFilter(display:excludingWindows:)` + `SCScreenshotManager.captureImage` 截图，输出尺寸 = 显示器 point 尺寸 × `backingScaleFactor`。
- 所有显示器并发截图，全部完成后再同时显示 Overlay 窗口，避免先后出现。
- 目标：热键按下到 Overlay 可见 < 200ms。`SCShareableContent` 的首次调用较慢，在 app 启动后预热一次。

**Overlay 窗口**

- `NSWindow` 子类：`styleMask = .borderless`，`level = .screenSaver`，`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`，`isOpaque = true`，重写 `canBecomeKey` 返回 `true`。
- 显示时调用 `NSApp.activate` 并使光标所在显示器的窗口成为 key，以接收键盘事件。
- 选区、遮罩、控制点、标注全部在一个自绘 `NSView` 中用 Core Graphics 绘制；工具栏和放大镜是子视图。
- 流程结束后窗口 `close()` 并释放冻结图引用，不缓存复用。

**窗口识别**

- 进入 Selecting 时调用一次 `CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)`，取 `kCGWindowBounds`、`kCGWindowLayer`、`kCGWindowOwnerPID`，保持返回的前后顺序（即 Z 序）。
- 过滤：仅保留 layer 为 0 的普通窗口、排除本进程窗口、排除尺寸小于 40×40 的窗口。
- 命中测试：按 Z 序取第一个包含光标的窗口，其 frame 与所在显示器求交集。
- 坐标：CG 窗口坐标原点在主显示器左上角，AppKit 在左下角。换算集中写在 `Support/ScreenGeometry.swift`，并写单元测试。

**坐标与缩放**

- 内部一律使用 point；只有在裁剪冻结图和输出文件时才乘以该显示器的 `backingScaleFactor`。
- 选区裁剪时对齐到整数像素。

**录制**

- `SCContentFilter(display:excludingWindows:)`，排除列表为录制边框窗口和 HUD 窗口；`SCStreamConfiguration` 设置 `sourceRect`（选区，显示器坐标）、`width/height`（像素，取偶数）、`minimumFrameInterval`、`showsCursor`、`pixelFormat = kCVPixelFormatType_32BGRA`、`capturesAudio`（系统声音）。
- 麦克风：macOS 15+ 使用 `SCStreamConfiguration.captureMicrophone`；macOS 14 上暂不支持麦克风，开关置灰并提示。
- `VideoWriter`：`AVAssetWriter` + `AVAssetWriterInput`（`expectsMediaDataInRealTime = true`），以第一帧的时间戳 `startSession`；丢弃 status 不是 `complete` 的帧。
- GIF 模式同样先录为临时 mp4（放在 `NSTemporaryDirectory()`），停止后转码，转码结束删除临时文件。
- 异常收尾：实现 `SCStreamDelegate.stream(_:didStopWithError:)`，出错时把已写入的内容正常 finish 并保存，然后通知用户。

**GIF 转码**

- `AVAssetReader` 按目标帧率逐帧读取 → 缩放到目标宽度 → `CGImageDestinationAddImage`，每帧设置 `kCGImagePropertyGIFDelayTime`，循环次数 0（无限）。
- 逐帧处理并放在 `autoreleasepool` 中，内存占用不随时长增长。
- 进度通过 `AsyncStream<Double>` 汇报给进度窗口；支持取消。

**贴图**

- `NSPanel`：`styleMask = [.borderless, .nonactivatingPanel]`，`level = .floating`，`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`，`hidesOnDeactivate = false`。
- 持有一份 `CGImage`；缩放只改窗口 frame，不重新采样原图。

**内存与性能**

- Idle 时不持有：任何 `SCStream`、Overlay 窗口、冻结图。
- 冻结图仅在流程期间存在，一块 5K 显示器约 60MB，流程结束立即释放并验证（Instruments / 内存图）。
- 不使用定时器轮询；放大镜跟随 `mouseMoved` 事件重绘。

## 5. 工程配置

### 5.1 project.yml 要点

- target `Shotpin`：type `application`，platform `macOS`，deploymentTarget `14.0`。
- Info.plist 键：`LSUIElement = YES`、`NSMicrophoneUsageDescription`、`CFBundleShortVersionString`、`CFBundleVersion`。
- 构建设置：`ENABLE_HARDENED_RUNTIME = YES`、`ENABLE_APP_SANDBOX = NO`、`SWIFT_STRICT_CONCURRENCY = complete`。
- entitlements：`com.apple.security.device.audio-input`。
- SPM 依赖：KeyboardShortcuts。
- target `ShotpinTests`：unit test bundle。

### 5.2 常用命令

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin -configuration Debug build
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin test
```

### 5.3 签名（重要）

屏幕录制权限绑定代码签名。ad-hoc 签名在每次重新编译后都会失去授权。开发期必须使用固定的签名身份（Apple Development 证书，或自建的自签名证书），在 `project.yml` 中通过 `DEVELOPMENT_TEAM` / `CODE_SIGN_IDENTITY` 配置，具体值放在不入库的 `Local.xcconfig` 中。建工程时向用户确认使用哪种。

### 5.4 .gitignore

`*.xcodeproj`、`DerivedData/`、`build/`、`.DS_Store`、`Local.xcconfig`、`xcuserdata/`。

## 6. 代码规范

- 类型与文件一一对应；单文件不超过约 400 行，超过则拆分。
- 不使用强制解包和 `try!`；可失败路径用 `throws` 或返回可选值，并用 `os.Logger` 记录（subsystem 为 Bundle ID）。
- 用户可见文案集中在 `Localizable.xcstrings`，提供简体中文和英文。
- 纯逻辑必须有单元测试：选区几何与约束、坐标换算、窗口命中测试、UndoStack、文件命名、状态机迁移。
- 涉及屏幕与权限的部分无法自动化测试，每个里程碑结束时给出手动验收清单并逐项说明结果。
- 提交粒度：一个里程碑内按功能点分多次提交，提交信息用英文祈使句。

## 7. 里程碑

每个里程碑结束时：可编译、测试通过、按验收项手动验证。

### M1 骨架与基础截图

- XcodeGen 工程、菜单栏图标与菜单、全局热键、权限检查与引导窗口。
- 冻结屏幕、拖拽框选、选区调整（控制点、移动、方向键微调）、尺寸标签。
- 输出：复制到剪贴板、保存到文件。
- 验收：
  - 按 `⌥A` 后 200ms 内出现冻结画面；框选后按 Enter，可在其他 app 中粘贴出图像，尺寸与标签一致。
  - 双显示器（不同缩放比）下，两块屏都被冻结，选区位置和输出内容正确。
  - 在全屏 app 上方可正常触发。
  - Esc 在任意阶段可退出，退出后内存回落到空闲水平。
  - 未授权屏幕录制时出现引导而非黑屏截图。

### M2 窗口识别、放大镜、贴图

- 悬停高亮窗口、单击选中；放大镜、坐标、色值、`C` 复制色值。
- 贴图窗口全部行为；`⌥S` 贴剪贴板图片 / 文本。
- 验收：悬停不同窗口高亮区域与窗口边界吻合；贴图可缩放、调透明度、跨 Space 可见、在全屏 app 上可见。

### M3 标注

- 七种标注工具、颜色与粗细、选中 / 移动 / 删除、撤销重做。
- 验收：标注后的复制 / 保存 / 贴图结果均包含标注；连续撤销可回到无标注状态。

### M4 录制视频

- 录制模式的工具栏、边框窗口、HUD、菜单栏状态、停止方式、系统声音、麦克风（macOS 15+）、通知。
- 验收：
  - 录制 30 秒 1080p 区域，输出 mp4 可在 QuickTime 播放，时长正确，画面不含边框和 HUD。
  - 录制期间 CPU 占用（Apple Silicon）低于 15%。
  - 录制中拔掉外接显示器或合盖，已录内容被保存且文件可播放。

### M5 录制 GIF、设置页、发布

- GIF 录制与转码进度、设置页全部项、登录时启动（`SMAppService`）。
- README（中英文）、截图演示、LICENSE、GitHub Actions：构建、测试、打 tag 时产出 `.dmg` 并发布到 Releases。
- 验收：10 秒 GIF 可在浏览器中正常循环播放；转码期间内存不随时长明显增长；从 Releases 下载的 dmg 可安装运行。

## 8. 后续可选项（不在当前范围）

- Sparkle 自动更新、Homebrew Cask。
- Developer ID 签名与公证。
- 更高质量的 GIF 编码（注意 gifski 为 AGPL，与 MIT 不兼容，不能直接集成）。
- 贴图分组、截图历史。
