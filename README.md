# KeyTandem

English · [繁體中文](README.zh-TW.md)

**Per-app input source switching and global shortcuts for apps and folders on macOS.**

Jump to an app with a shortcut and have its preferred input source ready when you arrive. Use another shortcut to open a folder you reach for every day. KeyTandem is a native menu bar app, formerly called KeyLocale.

## Install

Requires macOS 13 or later. The universal build supports Apple Silicon and Intel.

1. Download `KeyTandem-1.0.0.zip` from [GitHub Releases](https://github.com/LONAHOM23/KeyTandem/releases), unzip it, and move `KeyTandem.app` to Applications.
2. Open it and choose **Manage Rules…** from the KeyTandem menu bar icon.
3. Use **Add Apps…** to choose an app, set its input source, and optionally assign a shortcut. To assign a folder shortcut, drag a folder into the **Folder Shortcuts** tab.

Upgrading from KeyLocale? Quit the old app before opening KeyTandem. The bundle identifier and configuration location are unchanged, so your existing rules, shortcuts, language, and counts carry over. Don't run both copies at once.

The release build is ad-hoc signed, not Developer ID signed or notarized. If macOS blocks a download, verify its origin and follow [Apple's guidance for opening apps](https://support.apple.com/en-us/102445).

## What it does

- Selects an input source for each configured app. Unconfigured apps keep the current source. The list comes from macOS and isn't limited to ABC or Squirrel.
- Opens or focuses apps and opens folders with global keyboard shortcuts. Pressing an app's shortcut while it's already in front hides it.
- Shows cumulative counts for automatic input source switches, app opens, and folder opens.
- Offers English, Traditional Chinese, and Simplified Chinese. Rules and counts are stored locally. Accessibility permission isn't required.

## Input source switching and macOS

If an app returns to the last input source used in a specific document, macOS may be overriding the app rule. In **System Settings → Keyboard → Text Input → Input Sources → Edit… → All Input Sources**, turn off **Automatically switch to a document's input source** if you want the app rule to take precedence. This does not turn off manual switching with Control–Space. See [Apple's input source guide](https://support.apple.com/guide/mac-help/mchl84525d76/mac).

Rules are per app, not per website or per document. Not every third-party input method has been tested, and the shortcut checker may not detect every conflict with other tools.

## Build and test

On macOS with Xcode and a Swift 6 toolchain:

```sh
./scripts/build-app.sh
swift test
```

The build creates `dist/KeyTandem.app` without replacing an installed app. The original bundle identifier and settings directory are kept for upgrades from KeyLocale. The Swift module is still named `KeyLocale`.

Tests use temporary settings. Some tests need a macOS GUI session to read application identities; they don't switch the real input source or open an app. Global shortcut tests temporarily register Control–Option–Shift–Command–9 without pressing it.

See [CONTRIBUTING.md](CONTRIBUTING.md) for bug reports and diagnostics.

## License

KeyTandem is available under the [MIT License](LICENSE).
