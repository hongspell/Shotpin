# Shotpin User Guide

[简体中文](GUIDE.zh-CN.md)

This guide assumes you have never used Shotpin and do not write code. Follow it step by step.

> The pictures come from two places. Menus, the settings window and the permission window are
> captured from the real app. Pictures with a desktop behind them show the app's real interface
> drawn over a **synthetic sample desktop**, not anyone's actual screen.

## Contents

1. [What Shotpin does](#1-what-shotpin-does)
2. [Install it (no coding needed)](#2-install-it-no-coding-needed)
3. [First launch: allow Screen Recording](#3-first-launch-allow-screen-recording)
4. [Find Shotpin: the menu bar icon](#4-find-shotpin-the-menu-bar-icon)
5. [Take a screenshot](#5-take-a-screenshot)
6. [Draw on a screenshot](#6-draw-on-a-screenshot)
7. [Copy, save, save as](#7-copy-save-save-as)
8. [Pins: keep an image on screen](#8-pins-keep-an-image-on-screen)
9. [Record a video or a GIF](#9-record-a-video-or-a-gif)
10. [History: get an earlier screenshot back](#10-history-get-an-earlier-screenshot-back)
11. [Settings](#11-settings)
12. [Shortcut cheat sheet](#12-shortcut-cheat-sheet)
13. [Troubleshooting](#13-troubleshooting)
14. [Quit and uninstall](#14-quit-and-uninstall)

---

## 1. What Shotpin does

| Feature | In one sentence |
| --- | --- |
| Screenshot | Turn a part of your screen into a picture |
| Annotate | Draw boxes and arrows, write text, blur things out on that picture |
| Pin | Keep a picture floating above everything else so you can look at it while you work |
| Record video | Record what happens in a part of the screen as an mp4 video |
| Record GIF | The same, saved as an animated GIF that is easy to paste into a chat |
| History | Get back screenshots and recordings you made earlier |

Requires **macOS 14 or later**. Works on both Apple silicon and Intel Macs.

## 2. Install it (no coding needed)

**You do not need to clone the code.** Just download the installer:

1. Open the releases page: <https://github.com/hongspell/Shotpin/releases/latest>
2. Under **Assets** near the bottom, click `Shotpin-x.y.z.dmg` to download it (`x.y.z` is the
   version number).
3. Double-click the downloaded `.dmg` file. A window opens.
4. Drag the **Shotpin** icon in that window onto the **Applications** folder next to it.
5. Open **Finder › Applications** and double-click **Shotpin**.

### macOS refuses to open it the first time

Shotpin's installer is not notarized by Apple yet, so the first launch shows a warning such as
"Shotpin cannot be opened" or "the developer cannot be verified". That is expected. Do this
once and it will not come back:

1. Click **Done** in the warning (not "Move to Trash").
2. Open **System Settings › Privacy & Security** and scroll down.
3. Find the line saying Shotpin was blocked and click **Open Anyway** next to it.
4. Enter your Mac login password, then click **Open**.

On macOS 14 you can instead **right-click Shotpin in Applications › Open**, then click **Open**
in the dialog.

<details>
<summary>Comfortable with Terminal? One command replaces the steps above</summary>

```bash
xattr -dr com.apple.quarantine /Applications/Shotpin.app
```

</details>

## 3. First launch: allow Screen Recording

Shotpin cannot take screenshots or record without the Screen Recording permission. The first
time it starts, you see this window:

<img src="images/en/permission.png" width="460" alt="Shotpin needs Screen Recording access">

Do this:

1. Click **Open System Settings**.
2. System Settings opens on the **Screen & System Audio Recording** page. Find **Shotpin** in
   the list and turn its switch **on**. Enter your login password if asked.
3. macOS may say the app has to quit and reopen. Either answer is fine.
4. Go back to Shotpin's window and click **Relaunch**.

> **Do click Relaunch.** The permission only takes effect after Shotpin restarts. Without the
> restart your screenshots come out empty.

Everything Shotpin captures stays on your Mac. It never connects to the network.

## 4. Find Shotpin: the menu bar icon

Shotpin **has no window and does not appear in the Dock**. It lives only in the **menu bar at
the top right of the screen**, as a small camera-with-viewfinder icon.

Click the icon to open this menu:

<img src="images/en/menu.png" width="330" alt="Shotpin's menu bar menu">

| Menu item | What it does |
| --- | --- |
| Screenshot | Start a screenshot |
| Pin Clipboard | Pin the image or text on your clipboard to the screen |
| Record GIF | Start recording an animated GIF |
| Record Video | Start recording a video |
| History | Get back earlier screenshots and recordings |
| Open Screenshots Folder | Show the folder where screenshots are saved, in Finder |
| Open Recordings Folder | Show the folder where videos and GIFs are saved, in Finder |
| Close All Pins | Close every pin on the screen at once |
| Settings… | Open the settings window |
| Quit Shotpin | Quit completely |

**Everything can be done from this menu, with no shortcuts to remember.** The grey text on the
right of each item is its shortcut; learn those later if you like.

In the shortcuts, `⌥` is the **`Option`** key (second to the left of the space bar; some
keyboards label it `alt`). `⌥A` means: **hold `Option`, then press `A`**.

## 5. Take a screenshot

### Step 1: start

Either:

- click the menu bar icon › **Screenshot**, or
- press **`Option` + `A`** (hold `Option`, then press `A`).

The screen freezes and the pointer becomes a crosshair.

### Step 2: choose what to capture

**Option A: a whole window.** Move the pointer over a window. It gets a blue outline. **Click
once** to select it.

![A window outlined in blue while hovering, with the magnifier next to the pointer](images/select.png)

The small square next to the pointer is the **magnifier**. It shows an enlarged view of what is
under the pointer, the position and the color value, so you can aim precisely.

**Option B: any area.** Hold the left mouse button, **drag out a rectangle**, and release.

### Step 3: adjust it (optional)

The selection has 8 small round handles, and its size is shown at the top left.

- **Drag a handle** to resize.
- **Drag inside the selection** to move it.
- **Arrow keys `← ↑ → ↓`** move it by 1 pixel.
- **`Shift` + arrow** grows that side by 1 pixel.
- **`Option` + arrow** shrinks that side by 1 pixel.
- **Hold `Shift` while dragging** to get a square.

### Step 4: finish

Press **`Enter`** (Return). The screenshot is now on your clipboard. Go to Messages, Notes, Mail
or anywhere else and press `Command` + `V` to paste it.

**Changed your mind?** Press **`Esc`** (top left of the keyboard) at any time to cancel.

## 6. Draw on a screenshot

Once you have a selection, a toolbar appears below it. **Do not press Enter yet**: click a
toolbar button to draw on the screenshot.

<img src="images/toolbar.png" width="446" alt="The annotation toolbar and the style bar">

Top row, left to right:

| # | Button | How to use it |
| --- | --- | --- |
| 1 | Rectangle | Drag to draw a box |
| 2 | Ellipse | Drag to draw a circle or oval |
| 3 | Arrow | Drag from start to end. Hold `Shift` for horizontal, vertical or 45° |
| 4 | Pen | Drag to draw freehand |
| 5 | Text (Aa) | Click where the text should go, type, then click elsewhere or press `Command` + `Enter` |
| 6 | Mosaic | Drag over what you want to hide (a phone number, a password) |
| 7 | Counter (①) | Each click drops a numbered dot: 1, 2, 3 and so on |
| 8 | Undo | Take back the last step. Shortcut: `Command` + `Z` |
| 9 | Redo | Bring back what you undid. Shortcut: `Command` + `Y` |
| 10 | Pin (pushpin) | Pin this screenshot to the screen |
| 11 | Save (down arrow) | Save it as a file |
| 12 | Done (green check mark) | Copy to the clipboard and finish, same as `Enter` |
| 13 | Cancel (✕) | Throw this screenshot away |

The row below is the **style bar**: six dots on the left choose the color, three dots on the
right choose the thickness (the font size, for text). **Pick color and thickness first, then
draw.**

What it looks like when you are done drawing:

![A selection with annotations](images/annotate.png)

**Changing an annotation you already drew:**

- Click it to select it, then drag to move it.
- Press **`Delete`** to remove the selected one.
- With one selected, click a color or thickness in the style bar to restyle it.

Finally press **`Enter`**. This is the picture you get:

<img src="images/result.png" width="480" alt="The annotated screenshot">

## 7. Copy, save, save as

With a selection made (and any drawing done), you can finish in several ways:

| You want to | Do this | Result |
| --- | --- | --- |
| **Copy** it, to paste elsewhere | Press `Enter`, or `Command` + `C`, or double-click the selection, or click the green check mark | The picture is on the clipboard |
| **Save** it as a file | Press `Command` + `S`, or click the save button | Saved to the Pictures › Shotpin folder |
| **Save as**, choosing the place and name | **Hold `Option`** and click the save button | A dialog lets you choose where to save |
| **Pin** it to the screen | Press `Command` + `T`, or click the pushpin | The picture floats on the screen |
| **Give up** | Press `Esc`, or click ✕ | Nothing is kept (not in History either) |

- Saved files go to **Pictures › Shotpin** and are named like
  `Shotpin_2026-12-23_09.41.00.png`. Cannot find them? Menu bar icon ›
  **Open Screenshots Folder**.
- To also get a file every time you copy: Settings › General ›
  **Also save a file when copying a screenshot**.

**Just need a color value?** Start a screenshot and, before selecting anything, move the
pointer over the color and press **`C`**. The value (for example `#FF3B30`) is copied to the
clipboard.

## 8. Pins: keep an image on screen

A pin is a picture that **stays above every window**. It is still there when you switch windows
or desktops. Handy for keeping a reference in view while you work.

![A screenshot pinned to the screen](images/pin.png)

**How to pin:**

- While taking a screenshot, press **`Command` + `T`**: the area you just captured is pinned
  where it was.
- Press **`Option` + `S`** (or menu › **Pin Clipboard**): whatever is **on the clipboard** gets
  pinned. An image is pinned as it is; text is turned into a picture and pinned. So you can copy
  an image or some text anywhere, then press `Option` + `S`.

**Once it is pinned you can:**

| Action | Effect |
| --- | --- |
| Drag it | Move it |
| Scroll the mouse wheel (or two fingers on the trackpad) | Zoom in and out (10% to 500%) |
| Hold `Command` and scroll | Change the opacity, down to see-through |
| Right-click | Menu: Copy, Save to File, Actual Size (100%), Close, Close All Pins |
| Double-click | Close this pin |
| Click it, then press `Esc` | Close this pin |

To close every pin at once: menu bar icon › **Close All Pins**.

## 9. Record a video or a GIF

The two work almost the same way; only the saved format differs.

| | Video | GIF |
| --- | --- | --- |
| File format | `.mp4` | `.gif` |
| Sound | Yes | No |
| Length | Unlimited | Up to 60 seconds, then it stops by itself |
| Good for | Tutorials, demos, anything with sound | Short animations for chats and documents |
| Shortcut | `Option` + `V` | `Option` + `G` |

### Step 1: start

Click the menu bar icon › **Record Video** (or **Record GIF**), or press the shortcut from the
table. The screen freezes.

### Step 2: choose the area to record

Exactly as for a screenshot: click a window, or drag a rectangle.

![The recording toolbar appears below the chosen area](images/record.png)

### Step 3: choose the sound (video only)

The toolbar below the area:

<img src="images/record-toolbar.png" width="290" alt="The recording toolbar">

| Button | What it does |
| --- | --- |
| Speaker | Record the sound your Mac plays. Blue means on |
| Microphone | Record your voice (needs macOS 15 or later). The first time, macOS asks whether Shotpin may use the microphone: click **Allow** |
| `30 fps` | The current frame rate, for information only. Change it in Settings › Recording |
| Record | Start |
| ✕ | Cancel |

### Step 4: record

Click **Record**, or press **`Enter`**. The screen comes back to life, the recorded area gets a
red dashed outline, and a small black bar at its bottom right shows the elapsed time:

![Recording in progress: the red dashed outline and the timer bar](images/recording.png)

The outline and the timer bar are **not recorded**. Use your Mac normally now.

### Step 5: stop

Any of these:

- click the **white square** on the timer bar;
- click Shotpin's menu bar icon, which has turned into a **red stop button**;
- press the shortcut you started with again (`Option` + `V` or `Option` + `G`).

### Step 6: find the file

After you stop, a notification appears at the top right: "Video saved" or "GIF saved and
copied".

- **Click the notification** and Finder opens with the file selected. Press the **space bar**
  to preview it.
- Missed the notification? Menu bar icon › **Open Recordings Folder**, or pick the entry under
  **History**.
- The files are in the **Movies › Shotpin** folder.
- For a GIF, a progress bar is shown while it is being converted; wait for it to finish. The
  GIF file is also copied to the clipboard, so you can paste it straight into a chat.

> Shotpin does not play videos or GIFs itself. It only takes you to the file.

## 10. History: get an earlier screenshot back

Menu bar icon › **History** lists recent screenshots and recordings, newest first:

<img src="images/en/menu-history.png" width="460" alt="The History submenu">

- **Pick a screenshot**: it is pinned to the middle of the screen again. **Right-click** the
  pin and choose Copy or Save to File.
- **Pick a GIF or a video**: Finder opens with that file selected.
- **Clear History**: removes everything from the list.

Good to know:

- A screenshot is remembered once you finish it (copy, save or pin). One you cancelled with
  `Esc` is not.
- **Screenshots you only copied are kept as a copy too**, inside Shotpin's own folder. That is
  what makes it possible to get them back. If you do not want that, turn History off in
  Settings.
- The last 50 are kept by default; older ones are removed automatically.
- Clear History only deletes those copies. It **never deletes** your saved videos and GIFs, or
  screenshots you saved as files.

## 11. Settings

Menu bar icon › **Settings…**

<img src="images/en/settings.png" width="580" alt="The General tab of the settings window">

**General**

| Option | Meaning |
| --- | --- |
| Launch at login | Start Shotpin automatically when you log in |
| Save screenshots to | Where screenshots go. Click **Choose…** to pick another folder |
| Save recordings to | Where videos and GIFs go |
| Also save a file when copying a screenshot | Every copy also writes a file |
| Keep history | Off, or the last 20, 50 or 100 captures |

**Shortcuts**

<img src="images/en/settings-shortcuts.png" width="580" alt="The Shortcuts tab">

- **Change a shortcut**: click the box next to an item, then press the new key combination. It
  takes effect at once, with no restart.
- **Clear it**: click the ✕ in the box. A cleared action can then only be started from the menu.
- **Red warning**: red text under an item means another app already uses that shortcut, so
  pressing it never reaches Shotpin and you have to pick different keys. Without a conflict
  there is no red text.
- **"On this Mac, press fn + F1"**: shown when you choose a top-row key such as `F1`. It means
  you also have to hold the `fn` key at the bottom left.

**Recording**

| Option | Meaning |
| --- | --- |
| Video frame rate | 30 or 60. Higher is smoother and makes larger files |
| GIF frame rate | 8, 12 or 15. Higher is smoother and makes larger files |
| GIF maximum width | Wider GIFs are scaled down to this width. Lower it if your GIFs are too big |
| Show the mouse pointer in recordings | Whether the pointer appears in the recording |

**About**: shows the version number.

## 12. Shortcut cheat sheet

**Anywhere (global)**

| Keys | Action |
| --- | --- |
| `Option` + `A` | Screenshot |
| `Option` + `S` | Pin the image or text on the clipboard |
| `Option` + `G` | Record a GIF; press again while recording to stop |
| `Option` + `V` | Record a video; press again while recording to stop |

**While taking a screenshot or choosing the area to record**

| Keys | Action |
| --- | --- |
| `Esc` | Cancel, or go back one step |
| `Enter` | Screenshot: copy and finish. Recording: start |
| `Command` + `C` | Same as `Enter` |
| `Command` + `S` | Save as a file |
| `Command` + `T` | Pin |
| `Command` + `Z` | Undo an annotation |
| `Command` + `Y` | Redo an annotation |
| `Delete` | Delete the selected annotation |
| `← ↑ → ↓` | Move by 1 pixel |
| `Shift` + arrow | Grow that side by 1 pixel |
| `Option` + arrow | Shrink that side by 1 pixel |
| `C` | Before selecting: copy the color under the pointer |

Key symbols: `⌘` is Command, `⌥` is Option, `⇧` is Shift, `⌃` is Control.

## 13. Troubleshooting

**A shortcut does nothing at all, or opens a different app.**
Another app has taken that shortcut. Whoever claimed the keys first gets them, so Shotpin never
sees the key press. Open Shotpin's menu and you will find a warning at the top (the picture
shows `F1` and `F3` taken by Snipaste):

<img src="images/en/menu-conflict.png" width="400" alt="The warning at the top of the menu: F1, F3 in use by another app">

Click the warning to go straight to Settings › Shortcuts and pick different keys, or quit the
app that holds them. Choosing Screenshot from the menu always works.

**My screenshot shortcut is still `F1`, not `Option` + `A`.**
Versions up to 0.3.0 used `F1` for screenshots and `F3` for pinning, and an update keeps the
shortcuts you already had. To switch to the new defaults, open Settings › Shortcuts, click the
box and press `Option` + `A` (`Option` + `S` for Pin Clipboard). If you stay with `F1`, hold
`fn` as well, and do not run Snipaste at the same time: it uses the same two keys.

**I cannot find Shotpin's icon in the menu bar.**
First make sure it is running: open Applications and double-click Shotpin. If the menu bar is
crowded, the icon can be pushed out of view (common on MacBooks with a notch); quit a few other
menu bar apps and look again.

**My screenshots are black, empty, or show only the wallpaper.**
The Screen Recording permission is not in effect. Open **System Settings › Privacy & Security ›
Screen & System Audio Recording**, check that Shotpin's switch is on, then **quit Shotpin and
open it again**.

**After updating, it asks for the permission again.**
The installer is not properly signed yet, so macOS treats each new version as a new app and you
have to allow it once per update. In **Screen & System Audio Recording**, select the old Shotpin
line and click `−` below the list to remove it, turn the switch on again, then restart Shotpin.

**`Option` + `G` or `Option` + `V` does nothing.**
If you upgraded from 0.1.0, the recording shortcuts are still the old
`Option` + `Shift` + `G` / `V`. Change them in Settings › Shortcuts.

**I can no longer type `å`, `ß`, `©` or `√`.**
Those characters are normally typed with `Option` + `A`, `S`, `G` and `V`, which Shotpin's
shortcuts now use. If you need them, give those actions different keys in Settings › Shortcuts.

**My video has no sound.**
After choosing the area, look at the speaker button in the toolbar. Grey means off: click it so
it turns blue before you start. GIFs never have sound.

**My GIF file is too large.**
In Settings › Recording, lower **GIF maximum width** and **GIF frame rate**; or record a
smaller area for a shorter time.

**I want back a screenshot I only copied and never saved.**
Menu bar icon › History › pick it › right-click the pin › Save to File.

**I get no "saved" notification.**
Open **System Settings › Notifications › Shotpin** and turn on **Allow notifications**. Saving
works either way; the file is in the save folder.

## 14. Quit and uninstall

**Quit**: menu bar icon › **Quit Shotpin**.

**Uninstall**:

1. Quit Shotpin first.
2. Open **Finder › Applications** and drag **Shotpin** to the Trash.
3. Your saved screenshots and recordings are in Pictures › Shotpin and Movies › Shotpin. Keep
   them or delete them, as you like.

<details>
<summary>Remove the settings and the history copies as well (optional, uses Terminal)</summary>

```bash
rm -rf ~/Library/Application\ Support/Shotpin
```

```bash
defaults delete io.github.hongspell.shotpin
```

</details>

---

To build from source or contribute, see the [README](../README.md#build-from-source).
