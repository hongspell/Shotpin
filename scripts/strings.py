#!/usr/bin/env python3
"""Source of truth for user-visible strings. Regenerates Localizable.xcstrings.

Edit STRINGS below (key -> (English, Simplified Chinese)), then run:
    python3 scripts/strings.py
"""
import json
import os

STRINGS = {
    "menu.screenshot": ("Screenshot", "截图"),
    "menu.pin": ("Pin Clipboard", "贴图"),
    "menu.recordGIF": ("Record GIF", "录制 GIF"),
    "menu.recordVideo": ("Record Video", "录制视频"),
    "menu.stopRecording": ("Stop Recording", "停止录制"),
    "menu.history": ("History", "历史记录"),
    "menu.history.empty": ("No history yet", "暂无记录"),
    "menu.history.clear": ("Clear History", "清空历史记录"),
    "menu.history.video": ("Video", "视频"),
    "menu.openSaveFolder": ("Open Screenshots Folder", "打开截图目录"),
    "menu.openRecordingFolder": ("Open Recordings Folder", "打开录制目录"),
    "menu.closeAllPins": ("Close All Pins", "关闭全部贴图"),
    "menu.settings": ("Settings…", "设置…"),
    "menu.quit": ("Quit Shotpin", "退出 Shotpin"),
    "permission.windowTitle": ("Shotpin", "Shotpin"),
    "permission.title": ("Shotpin needs Screen Recording access", "Shotpin 需要「屏幕录制」权限"),
    "permission.body": (
        "Shotpin captures your screen to take screenshots and record GIFs and videos. "
        "Everything stays on this Mac; Shotpin never connects to the network.",
        "Shotpin 需要读取屏幕内容才能截图、录制 GIF 和视频。所有内容只保存在本机，Shotpin 不会联网。"),
    "permission.relaunchHint": (
        "1. Click “Open System Settings” and turn on Shotpin under Screen & System Audio Recording.\n"
        "2. Come back and click “Relaunch” — the permission only takes effect after a restart.",
        "1. 点击「打开系统设置」，在「录屏与系统录音」中打开 Shotpin。\n"
        "2. 回到这里点击「重新启动」——权限在重启 Shotpin 后才会生效。"),
    "permission.hotkeyNote": (
        "Tip: the default hotkeys are F1 (screenshot) and F3 (pin). Macs use the F keys as media keys "
        "by default, so press Fn+F1, or pick other shortcuts in Settings › Shortcuts.",
        "提示：默认热键为 F1（截图）和 F3（贴图）。Mac 默认把 F 键用作媒体键，需要按 Fn+F1，"
        "或者在「设置 › 快捷键」中改成其他组合键。"),
    "permission.openSettings": ("Open System Settings", "打开系统设置"),
    "permission.relaunch": ("Relaunch", "重新启动"),
    "tool.rectangle": ("Rectangle", "矩形"),
    "tool.ellipse": ("Ellipse", "椭圆"),
    "tool.arrow": ("Arrow (hold ⇧ for 45°)", "箭头（按住 ⇧ 锁定 45°）"),
    "tool.pen": ("Pen", "画笔"),
    "tool.text": ("Text (⌘Enter to finish)", "文字（⌘Enter 完成）"),
    "tool.mosaic": ("Mosaic", "马赛克"),
    "tool.counter": ("Numbered marker", "序号"),
    "toolbar.undo": ("Undo (⌘Z)", "撤销（⌘Z）"),
    "toolbar.redo": ("Redo (⌘Y)", "重做（⌘Y）"),
    "record.systemAudio": ("Record system audio", "录制系统声音"),
    "record.microphone": ("Record microphone", "录制麦克风"),
    "record.microphoneUnavailable": ("Microphone recording needs macOS 15 or later", "录制麦克风需要 macOS 15 或更高版本"),
    "record.start": ("Record", "开始录制"),
    "record.startTooltip": ("Start recording (Enter)", "开始录制（Enter）"),
    "record.microphoneDenied.title": ("Microphone access is off", "没有麦克风权限"),
    "record.microphoneDenied.body": (
        "Allow Shotpin under System Settings › Privacy & Security › Microphone to record your voice.",
        "请在「系统设置 › 隐私与安全性 › 麦克风」中允许 Shotpin，才能录制麦克风声音。"),
    "record.saved.video": ("Video saved", "视频已保存"),
    "record.saved.gif": ("GIF saved and copied", "GIF 已保存并复制"),
    "record.failed.title": ("Recording failed", "录制失败"),
    "record.failed.body": ("Nothing was recorded.", "没有录到任何内容。"),
    "record.interrupted.title": ("Recording was interrupted", "录制被中断"),
    "record.interrupted.body": ("What was recorded so far has been saved.", "已录制的内容已保存。"),
    "gif.encoding": ("Creating GIF…", "正在生成 GIF…"),
    "gif.cancel": ("Cancel", "取消"),
    "settings.windowTitle": ("Shotpin Settings", "Shotpin 设置"),
    "settings.general": ("General", "通用"),
    "settings.shortcuts": ("Shortcuts", "快捷键"),
    "settings.recording": ("Recording", "录制"),
    "settings.about": ("About", "关于"),
    "settings.launchAtLogin": ("Launch at login", "登录时启动"),
    "settings.imageDirectory": ("Save screenshots to", "截图保存目录"),
    "settings.recordingDirectory": ("Save recordings to", "录制保存目录"),
    "settings.choose": ("Choose…", "选择…"),
    "settings.autoSave": ("Also save a file when copying a screenshot", "复制截图时同时保存文件"),
    "settings.history": ("Keep history", "保留历史记录"),
    "settings.history.off": ("Off", "关闭"),
    "settings.history.count": ("Last %ld captures", "最近 %ld 条"),
    "settings.history.note": (
        "Screenshots are kept as copies inside Shotpin's own folder, including ones you only copied. "
        "Recordings are remembered by where they were saved.",
        "截图会在 Shotpin 自己的目录里留一份副本，只复制、没保存的也会留；录制只记录保存位置。",
    ),
    "settings.shortcutsNote": (
        "To change a shortcut, click its field and press the new keys. Click the ✕ to remove it. "
        "F keys need fn unless “Use F1, F2, etc. keys as standard function keys” is on in System Settings.",
        "要更换快捷键：点一下输入框，再按下新的组合键。点 ✕ 可以清空。"
        "除非在系统设置里打开了「将 F1、F2 等键用作标准功能键」，否则 F 键要同时按住 fn。"),
    "settings.shortcutTaken": (
        "Another app (Snipaste, for example) already uses this shortcut, so pressing it never reaches "
        "Shotpin. Pick different keys here, or quit that app.",
        "这个快捷键已被别的应用占用（例如 Snipaste），按下去 Shotpin 收不到。请在这里换一组按键，或者退出那个应用。"),
    "settings.shortcutNeedsFn": ("On this Mac, press %@.", "在这台 Mac 上要按 %@。"),
    "menu.pressKeys": ("Press %@", "按 %@"),
    "menu.hotkeyConflict": ("%@ in use by another app. Change…", "%@ 已被别的应用占用，点此更换…"),
    "settings.videoFPS": ("Video frame rate", "视频帧率"),
    "settings.gifFPS": ("GIF frame rate", "GIF 帧率"),
    "settings.gifMaxWidth": ("GIF maximum width: %ld px", "GIF 最大宽度：%ld px"),
    "settings.showsCursor": ("Show the mouse pointer in recordings", "录制时显示鼠标指针"),
    "settings.version": ("Version %@", "版本 %@"),
    "settings.license": ("Open source under the MIT License", "基于 MIT 许可证开源"),
    "toolbar.pin": ("Pin to screen (⌘T)", "贴到屏幕上（⌘T）"),
    "pin.copy": ("Copy", "复制"),
    "pin.save": ("Save to File", "保存到文件"),
    "pin.resetZoom": ("Actual Size (100%)", "还原 100%"),
    "pin.close": ("Close", "关闭"),
    "toolbar.save": ("Save (⌘S, ⌥-click to choose a location)", "保存（⌘S，按住 ⌥ 点击可选择位置）"),
    "toolbar.copy": ("Copy and finish (Enter)", "复制并完成（Enter）"),
    "toolbar.cancel": ("Cancel (Esc)", "取消（Esc）"),
}


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    catalog = {"sourceLanguage": "en", "strings": {}, "version": "1.0"}
    for key in sorted(STRINGS):
        english, chinese = STRINGS[key]
        catalog["strings"][key] = {
            "extractionState": "manual",
            "localizations": {
                "en": {"stringUnit": {"state": "translated", "value": english}},
                "zh-Hans": {"stringUnit": {"state": "translated", "value": chinese}},
            },
        }
    path = os.path.join(root, "Shotpin", "Resources", "Localizable.xcstrings")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(catalog, handle, ensure_ascii=False, indent=2, sort_keys=True)
        handle.write("\n")


if __name__ == "__main__":
    main()
