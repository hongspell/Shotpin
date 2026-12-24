# Shotpin

A lightweight macOS tool for screenshots, GIFs and screen recordings, with Snipaste-style
interaction: one hotkey in, everything doable from the keyboard.

[简体中文](README.zh-CN.md) · **[Step-by-step user guide](docs/GUIDE.md)**

![Annotating a selection](docs/images/annotate.png)

- **Screenshot** — the screen freezes, hover to pick a window or drag a region, annotate, then
  copy, save or pin.
- **Pin** — keep a screenshot or the clipboard image/text floating above every window and Space.
- **Record** — record the selected region as an mp4 (H.264, optional system audio and
  microphone) or as a GIF.
- **Light** — a menu bar app with no Dock icon, about 10 MB of memory when idle, no network
  access at all.

Requires macOS 14 or later. Apple Silicon and Intel.

## Screenshots

| Hover to pick a window, with a pixel magnifier | Pick a region to record |
| --- | --- |
| ![Window highlight and magnifier](docs/images/select.png) | ![Recording toolbar](docs/images/record.png) |

The copied or saved result of the annotated selection above:

<img src="docs/images/result.png" width="480" alt="Annotated screenshot output">

These images are rendered from the app's own overlay views over a synthetic desktop, so they
contain nobody's real screen. Regenerate them with `scripts/make-guide-images.sh`.

## Install

Download `Shotpin-x.y.z.dmg` from [Releases](https://github.com/hongspell/Shotpin/releases) and
drag Shotpin to Applications.

You do not need to clone the repository just to use the app.

Release builds are not notarized yet, so the first launch needs one extra step: dismiss the
warning with **Done**, then click **Open Anyway** in System Settings › Privacy & Security (on
macOS 14 you can instead right-click Shotpin in Applications and choose **Open**), or run

```bash
xattr -dr com.apple.quarantine /Applications/Shotpin.app
```

On first launch Shotpin asks for **Screen Recording** permission (System Settings › Privacy &
Security › Screen & System Audio Recording). Grant it, then click **Relaunch** in Shotpin's
guide window.

## Shortcuts

Global hotkeys (change or clear them in Settings › Shortcuts):

| Default | Action |
|---|---|
| `Fn` + `F1` | Screenshot |
| `Fn` + `F3` | Pin the clipboard image or text |
| `⌥G` | Record a GIF (press again to stop) |
| `⌥V` | Record a video (press again to stop) |

The shortcuts are stored as `F1` and `F3`. Macs use the top row as media keys by default, so you
hold `Fn` as well; the menu says so. If another app already uses a shortcut (Snipaste takes `F1`
and `F3`), the key press never reaches Shotpin: the menu and Settings › Shortcuts show a warning,
and you can pick other keys there.

While the overlay is open:

| Key | Action |
|---|---|
| `Esc` | Cancel / step back |
| `Enter`, `⌘C`, double-click | Copy and finish (screenshot) · start recording |
| `⌘S` | Save to the default folder (⌥-click the button to choose a location) |
| `⌘T` | Pin to the screen |
| `⌘Z` / `⌘Y` | Undo / redo annotations |
| `← ↑ → ↓` | Move the pointer (selecting) or the selection (adjusting) by 1 px |
| `⇧` + arrows | Grow the selection on that side by 1 px |
| `⌥` + arrows | Shrink the selection on that side by 1 px |
| `C` | Copy the HEX color under the pointer and exit |
| `⇧` while dragging | Square selection · 45° arrows |
| `Delete` | Delete the selected annotation |

History: the menu bar icon › **History** lists recent screenshots and recordings. Picking a
screenshot pins it again (copy or save it from its context menu); picking a recording shows the
file in Finder. Screenshots are kept as copies in `~/Library/Application Support/Shotpin/History`,
including ones you only copied. Set how many to keep (50 by default) or turn it off in
Settings › General; **Clear History** deletes those copies but never your saved recordings.

Pins: drag to move, scroll to zoom (10–500 %), `⌘`+scroll for opacity, double-click or `Esc`
to close, right-click for more.

Output goes to `~/Pictures/Shotpin` (screenshots) and `~/Movies/Shotpin` (recordings) as
`Shotpin_yyyy-MM-dd_HH.mm.ss.png / .mp4 / .gif`.

## Build from source

The project is defined in `project.yml` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)).

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin -configuration Debug build
xcodebuild -project Shotpin.xcodeproj -scheme Shotpin test
```

Without Xcode, the Command Line Tools are enough:

```bash
scripts/build-app.sh          # builds and signs build/Shotpin.app
scripts/test.sh               # runs the unit tests
```

Debug builds also have a smoke test for the parts that need Screen Recording permission
(freeze, crop, a 3-second recording, GIF transcoding); it writes its results to a folder and quits:

```bash
open -n build/Shotpin.app --args --self-test /tmp/shotpin-selftest
```

### Signing

macOS ties the Screen Recording permission to the code signature, and an ad-hoc signature
changes with every build — you would have to re-grant the permission each time. Use a stable
identity instead (an Apple Development certificate or a self-signed code-signing certificate)
and put it in `Local.xcconfig`, which is not checked in:

```
CODE_SIGN_IDENTITY = Shotpin Dev
```

Both the Xcode project and `scripts/build-app.sh` read this file.

### Notes

- The only third-party dependency is
  [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) (MIT), pinned to
  1.15.0 — the last version that compiles without Xcode's SwiftUI macro plugins, so both build
  paths use the same code.
- User-visible strings live in `scripts/strings.py`; run `python3 scripts/strings.py` to
  regenerate `Localizable.xcstrings`.
- The design document is [docs/DESIGN.md](docs/DESIGN.md).

## License

[MIT](LICENSE)
