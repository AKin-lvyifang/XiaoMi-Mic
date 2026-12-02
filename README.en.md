# Remote Settings · XiaoMi-Mic

![Remote Settings v0.1.0: turn your remote into Mac shortcuts](assets/images/release-header.png)

[中文](README.md) · [Download for macOS](https://github.com/AKin-lvyifang/XiaoMi-Mic/releases/latest) · [Report an issue](https://github.com/AKin-lvyifang/XiaoMi-Mic/issues)

Use a Xiaomi Bluetooth Remote 2 Pro to control your Mac. The microphone button defaults to **Fn for voice input with WeChat Input**. Map other buttons to keyboard shortcuts, applications, Show Desktop or Mission Control. Save changes to apply them immediately, then close the settings window and keep the app running in the menu bar.

This is an independent derivative of [SayAll](https://github.com/HD838A/remote-mic-app), licensed under GPL-3.0-only. It is not affiliated with or endorsed by Xiaomi, Tencent, OpenAI or the official SayAll project.

## Install

The v0.1.1 DMG supports **Apple Silicon Macs with macOS 14 or later**. A Windows installer is not available yet. The app's interface is currently in Chinese.

1. Download `XiaoMi-Mic-v0.1.1-macos-arm64.dmg` from [Releases](https://github.com/AKin-lvyifang/XiaoMi-Mic/releases/latest).
2. Open the DMG, drag “遥控设置” into `Applications`, then launch it from Applications.
3. This release uses a local signing identity, without Apple Developer ID signing or notarization. If macOS blocks the first launch, review the app's message in **System Settings → Privacy & Security** and choose **Open Anyway**. You do not need to install or trust the author's certificate.
4. Pair the Xiaomi Bluetooth Remote 2 Pro in macOS Bluetooth settings. Open the app's **连接与后台** (Connection & Background) page.
5. Grant **Input Monitoring** and **Accessibility** using the permission buttons. Drag the app card into the corresponding system list and enable its switch. Quit and reopen the app if macOS asks you to.

The connection page should show the remote as connected and both button permissions as active.

![Connection and button permissions](assets/images/connection.png)

## WeChat Input: hold Fn to speak

Install and enable **WeChat Input for macOS**, and select Fn as its voice-input trigger. WeChat Input handles speech recognition and inserts the text into your focused text field.

1. Switch to WeChat Input and focus a text field. First test **Fn on your computer keyboard**. Holding it should show WeChat Input's green microphone indicator, and releasing it should end dictation. If this does not work, check WeChat Input's voice settings and microphone permission first.
2. In **麦克风键用途** (Microphone Button), choose **映射按键** (Map Key), then **Fn**.
3. Click **保存并应用** (Save & Apply), or **保存并启动** (Save & Start) if the service is paused.
4. Return to a text field, hold the remote's microphone button to speak, then release it. The same voice-input indicator should appear and recognized text should follow.

Pressing the remote button presses Fn; releasing it releases Fn. Short and long presses follow your actual button action. Left Command, Right Command and Right Option are also available; select the same trigger in your input method.

**Triggering dictation and capturing sound are separate.** The DMG does not include the `MiRemoteV 2ch` virtual audio driver. You do not need it when using your Mac's built-in or an existing microphone; a “MiRemoteV 2ch not detected” message does not prevent key mapping.

To speak into the remote itself, install `MiRemoteV 2ch`:

1. Open Terminal, run the line below and enter your Mac login password when asked (or run `scripts/install-mic-driver.sh` from a source checkout):

   ```bash
   curl -fsSL https://raw.githubusercontent.com/AKin-lvyifang/XiaoMi-Mic/main/scripts/install-mic-driver.sh | bash
   ```

   The script downloads the notarized installer from the official [SayAll](https://github.com/HD838A/remote-mic-app/releases/tag/v1.9.21) release, verifies its checksum and signature, and installs only the driver. SayAll.app is not installed, so the two apps do not compete for the remote.
2. Reopen Remote Settings; the 声音通道 (audio route) card on 连接与后台 (Connection) should report MiRemoteV 2ch.
3. In WeChat Input's voice settings, set the microphone to `MiRemoteV 2ch`.

To remove it, append ` -s -- --uninstall` to the command above. Tested on an Apple silicon Mac (macOS 15) with Xiaomi Bluetooth Remote 2 Pro and WeChat Input: speech into the remote produces text.

![Map the microphone button to Fn](assets/images/voice-key.png)

## Map other buttons

On **按键映射** (Button Mapping), select a button in the remote diagram, select single click, double click or long press, choose its action, and save. **Clicking the diagram edits settings; press the physical remote to perform an action.**

| Use | Example setting |
| --- | --- |
| Show the desktop | TV → single click → system function → Show Desktop |
| View all windows | TV → single click → system function → Mission Control |
| Search the Mac | Menu → system function → Spotlight |
| Launch an application | Home → open app → choose an application |
| Copy, paste or another shortcut | Select a button → shortcut → choose or record a combination |
| Scroll or page repeatedly | Up/Down preset → scroll or page → apply to draft → save |

The power button retains its original behavior and is not remapped. The navigation ring is treated as five separate buttons: Up, Down, Left, Right and OK. **Touch swipes are not supported.** Up/Down presets clear those two buttons' double-click and long-press actions to enable immediate repetition; other buttons keep their settings.

![Custom button shortcuts](assets/images/key-mapping.png)

## Alternative: Codex dictation

With Codex for macOS installed, select **Codex 语音** (Codex Voice) on the microphone page and save. Holding the microphone button attempts to open or activate Codex, focus its composer and start dictation. Releasing it ends dictation. This mode depends on Codex's current `Control + Shift + D` shortcut, available dictation feature and microphone permission. Choose either this mode or key mapping.

## Background use and troubleshooting

- **Open settings:** launch “遥控设置” from Applications, or use the remote icon in the menu bar.
- **Close the window:** saved mappings keep running. Pause stops processing; Quit ends the app.
- **Automatic connection:** while the app is running and not paused, it recognizes the paired remote. Enable **登录 Mac 后启动** (Launch at Login) on the connection page and save to start after login.
- **Permissions enabled but no response:** make sure permissions apply to the installed copy in Applications. Click **重新检测** (Check Again) on the connection page and reopen the app if macOS requests it. Confirm your settings are saved and the service is not paused.
- **Fn responds but no text appears:** test the computer's Fn key first. Check WeChat Input, its trigger key and the actual microphone. Key mapping does not configure the input method for you.
- **Single-click delay:** setting double-click or long-press actions requires a gesture detection interval. Use Up/Down presets for immediate repetition.

## Source and license

Built with SwiftUI and AppKit. See [BUILDING.md](BUILDING.md) for source builds. Intel and Windows installers are not included in this release.

The software is licensed under [GPL-3.0-only](LICENSE.md). Use, modification and redistribution, including commercial use, are permitted under the GPL's terms; this project adds no non-commercial restriction. See [COPYRIGHT.md](COPYRIGHT.md) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for attribution.
