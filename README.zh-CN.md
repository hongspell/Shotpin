# Shotpin

一个轻量的 macOS 截图 / 录 GIF / 录视频工具，交互对标 Snipaste：一个热键进入，键盘可以完成全部操作。

[English](README.md) · **[使用指南（新手从这里开始）](docs/GUIDE.zh-CN.md)**

![标注选区](docs/images/annotate.png)

- **截图**：冻结屏幕，悬停自动识别窗口或拖拽框选，标注后复制、保存或贴图。
- **贴图**：把截图或剪贴板里的图片 / 文字钉在所有窗口和 Space 的最上层。
- **录制**：对选定区域录制 mp4（H.264，可选系统声音和麦克风）或 GIF。
- **轻**：菜单栏应用，没有 Dock 图标，空闲内存约 10 MB，不发起任何网络请求。

需要 macOS 14 或更高版本，支持 Apple Silicon 和 Intel。

## 截图演示

| 悬停识别窗口，带像素放大镜 | 框选录制区域 |
| --- | --- |
| ![窗口高亮与放大镜](docs/images/select.png) | ![录制工具栏](docs/images/record.png) |

上面那次标注复制 / 保存出来的结果：

<img src="docs/images/result.png" width="480" alt="带标注的截图输出">

这些图片由应用自身的 Overlay 视图在一张合成桌面上渲染得到，不包含任何人的真实屏幕。
重新生成：`scripts/make-guide-images.sh`。

## 安装

从 [Releases](https://github.com/hongspell/Shotpin/releases) 下载 `Shotpin-x.y.z.dmg`，把 Shotpin 拖进「应用程序」。

不需要 clone 代码；只是使用的话，下载 dmg 就够了。一步一步的图文说明见 [使用指南](docs/GUIDE.zh-CN.md)。

发布包目前没有做公证，首次打开需要多一步：打开后在提示里点「完成」，再到 **系统设置 › 隐私与安全性** 里点
**仍要打开**（macOS 14 也可以在「应用程序」里右键点击 Shotpin 选择 **打开**），或者执行

```bash
xattr -dr com.apple.quarantine /Applications/Shotpin.app
```

首次启动时 Shotpin 会申请 **屏幕录制** 权限（系统设置 › 隐私与安全性 › 录屏与系统录音）。授权后在 Shotpin 的引导窗口里点击 **重新启动**。

## 快捷键

全局热键（可在「设置 › 快捷键」中修改或清空）：

| 默认键 | 功能 |
|---|---|
| `Fn` + `F1` | 截图 |
| `Fn` + `F3` | 贴图（剪贴板图片或文字） |
| `⌥G` | 录 GIF（录制中再按一次停止） |
| `⌥V` | 录视频（录制中再按一次停止） |

快捷键本身存的是 `F1` 和 `F3`。Mac 默认把最上面一排用作媒体键，所以要同时按住 `Fn`，菜单里会写明。
如果别的应用已经占用了某个快捷键（Snipaste 会占用 `F1` 和 `F3`），按键到不了 Shotpin：
菜单和「设置 › 快捷键」会给出警告，在那里换一组按键即可。

Overlay 内按键：

| 键 | 功能 |
|---|---|
| `Esc` | 取消 / 退一步 |
| `Enter`、`⌘C`、双击选区 | 截图：复制并退出；录制：开始录制 |
| `⌘S` | 保存到默认目录（按住 ⌥ 点击保存按钮可选择位置） |
| `⌘T` | 贴图 |
| `⌘Z` / `⌘Y` | 撤销 / 重做标注 |
| `← ↑ → ↓` | 选区前：光标移动 1px；调整时：选区移动 1px |
| `⇧` + 方向键 | 选区对应方向的边向外扩 1px |
| `⌥` + 方向键 | 选区对应方向的边向内缩 1px |
| `C` | 复制光标处色值（HEX）并退出 |
| 拖拽时按住 `⇧` | 框选锁定正方形；箭头锁定 45° |
| `Delete` | 删除选中的标注 |

历史记录：菜单栏图标 ›「历史记录」列出最近的截图和录制。点截图会把它重新贴到屏幕上（右键可复制或保存），点录制会在
Finder 里显示文件。截图会在 `~/Library/Application Support/Shotpin/History` 里留一份副本，只复制、没保存的也会留；
保留条数（默认 50）或关闭都在「设置 › 通用」里，「清空历史记录」会删除这些副本，但不会动你保存的录制文件。

贴图：拖动移动，滚轮缩放（10%–500%），`⌘` + 滚轮调透明度，双击或 `Esc` 关闭，右键有更多操作。

输出保存在 `~/Pictures/Shotpin`（截图）和 `~/Movies/Shotpin`（录制），文件名为
`Shotpin_yyyy-MM-dd_HH.mm.ss.png / .mp4 / .gif`。

## 从源码构建

工程由 `project.yml` 定义（[XcodeGen](https://github.com/yonaskolb/XcodeGen)）。

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin -configuration Debug build
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin test
```

没有 Xcode 时，只装 Command Line Tools 也可以：

```bash
scripts/build-app.sh          # 构建并签名 build/Shotpin.app
scripts/test.sh               # 运行单元测试
```

Debug 构建还带一个自检入口，覆盖需要屏幕录制权限的部分（冻结、裁剪、3 秒录制、GIF 转码），结果写入指定目录后自动退出：

```bash
open -n build/Shotpin.app --args --self-test /tmp/shotpin-selftest
```

### 签名

macOS 的屏幕录制授权绑定代码签名，而 ad-hoc 签名每次编译都会变，每次都要重新授权。开发时请使用固定的签名身份
（Apple Development 证书或自建的自签名代码签名证书），写在不入库的 `Local.xcconfig` 里：

```
CODE_SIGN_IDENTITY = Shotpin Dev
```

Xcode 工程和 `scripts/build-app.sh` 都会读取这个文件。

### 说明

- 唯一的第三方依赖是 [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)（MIT），
  固定在 1.15.0——这是最后一个不依赖 Xcode 的 SwiftUI 宏插件就能编译的版本，这样两条构建路径用的是同一份代码。
- 用户可见文案集中在 `scripts/strings.py`，修改后执行 `python3 scripts/strings.py` 重新生成 `Localizable.xcstrings`。
- 设计文档见 [docs/DESIGN.md](docs/DESIGN.md)。

## 许可证

[MIT](LICENSE)
