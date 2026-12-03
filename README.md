<p align="center">
  <img src="docs/images/keytandem-icon.png" width="96" height="96" alt="">
</p>

<h1 align="center">KeyTandem</h1>

<p align="center"><strong>Switch apps. Your input method follows.</strong></p>

<p align="center">Mac 自動切換輸入法：為不同 App 指定輸入法，也能用全域快捷鍵開啟 App 和資料夾。</p>

<p align="center">
  <a href="https://github.com/LONAHOM23/KeyTandem/releases/latest"><strong>Download for Mac</strong></a><br>
  Free and open source · macOS 13+ · Apple Silicon &amp; Intel
</p>

<p align="center">
  English · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/images/app-rules.png" width="860" alt="KeyTandem's App Rules window showing input sources and launch shortcuts for six apps."><br>
  <sub>Example rules: Ableton Live → ABC · WeChat → Squirrel</sub>
</p>

**A macOS automatic input source switcher with global shortcuts for apps and folders.**

KeyTandem lives in your Mac’s menu bar. Jump to an app with a shortcut and have its preferred input source ready when you arrive, or use another shortcut to open a folder you reach for every day.

## Install

Requires macOS 13 or later. The universal build supports Apple Silicon and Intel.

1. Download `KeyTandem-1.0.0.zip` from [GitHub Releases](https://github.com/LONAHOM23/KeyTandem/releases), unzip it, and move `KeyTandem.app` to Applications.
2. Open it and choose **Manage Rules…** from the KeyTandem menu bar icon.
3. Use **Add Apps…** to choose an app, set its input source, and optionally assign a shortcut. To assign a folder shortcut, drag a folder into the **Folder Shortcuts** tab.

The release build is ad-hoc signed, not Developer ID signed or notarized. If macOS blocks a download, verify its origin and follow [Apple's guidance for opening apps](https://support.apple.com/en-us/102445).

## What it does

- Lets you set up macOS per-app input method rules: for example, choose Squirrel for a chat app and ABC for an editor. The list comes from macOS and isn't limited to those two options. Unconfigured apps keep the current source.
- Opens or focuses apps and opens folders with global keyboard shortcuts. Pressing an app's shortcut while it's already in front hides it.
- Shows cumulative counts for automatic input source switches, app opens, and folder opens.
- Offers English, Traditional Chinese, and Simplified Chinese. Rules and counts are stored locally. Accessibility permission isn't required.

KeyTandem also works as an automatic keyboard layout switcher for Mac: choose an enabled, selectable layout in an app rule, and KeyTandem applies it when that app comes to the front.

## Input source switching and macOS

If an app returns to the last input source used in a specific document, macOS may be overriding the app rule. In **System Settings → Keyboard → Text Input → Input Sources → Edit… → All Input Sources**, turn off **Automatically switch to a document's input source** if you want the app rule to take precedence. You can still use Control–Space to switch manually with the macOS input method switcher. See [Apple's input source guide](https://support.apple.com/guide/mac-help/mchl84525d76/mac).

Rules are per app, not per website or per document. Not every third-party input method has been tested, and the shortcut checker may not detect every conflict with other tools.

## Build and test

On macOS with Xcode and a Swift 6 toolchain:

```sh
./scripts/build-app.sh
swift test
```

The build creates `dist/KeyTandem.app` without replacing an installed app.

Tests use temporary settings. Some tests need a macOS GUI session to read application identities; they don't switch the real input source or open an app. Global shortcut tests temporarily register Control–Option–Shift–Command–9 without pressing it.

See [CONTRIBUTING.md](CONTRIBUTING.md) for bug reports and diagnostics.

## Developer

LonaHom · [GitHub](https://github.com/LONAHOM23) · [YouTube](https://www.youtube.com/@LonaHom) · [Xiaohongshu](https://xhslink.cn/o/7ncB6esZNYj) · [Instagram](https://www.instagram.com/lonahom/)

## License

KeyTandem is available under the [MIT License](LICENSE).
