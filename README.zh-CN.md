<p align="center">
  <img src="docs/images/keytandem-icon.png" width="96" height="96" alt="">
</p>

<h1 align="center">KeyTandem</h1>

<p align="center"><strong>切换 App，输入法跟着换。</strong></p>

<p align="center">
  <a href="https://github.com/LONAHOM23/KeyTandem/releases/latest"><strong>下载 Mac 版</strong></a><br>
  免费开源 · macOS 13 及以上 · Apple Silicon 和 Intel
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · 简体中文
</p>

<p align="center">
  <img src="docs/images/app-rules.png" width="860" alt="KeyTandem 的 App 规则窗口，显示六个 App 的输入法和打开快捷键。"><br>
  <sub>示例规则：Ableton Live → ABC · 微信 → 鼠须管</sub>
</p>

**让 Mac 按 App 自动切换输入法，用全局快捷键打开 App 和文件夹。**

KeyTandem 是一款 macOS 菜单栏工具。如果你想在 Mac 上为不同 App 使用不同输入法，可以让微信自动用中文输入法，切回工作 App 时自动换成 ABC。常用的项目文件夹也可以用快捷键直接打开。

## 安装

需要 macOS 13 或更高版本，支持 Apple Silicon 和 Intel。

1. 从 [GitHub Releases](https://github.com/LONAHOM23/KeyTandem/releases) 下载 `KeyTandem-1.0.0.zip`，解压后将 `KeyTandem.app` 拖到「应用程序」文件夹。
2. 打开 App，从菜单栏的 KeyTandem 图标选择「管理規則…」，然后在窗口右上角选择「简体中文」。切换后，菜单项会显示为「管理规则…」。
3. 在「App 规则」页点「添加 App…」，为选中的 App 指定输入法，也可以设置「打开快捷键」。在「文件夹快捷键」页可从访达拖入文件夹，或点「添加文件夹…」。

发布包使用临时签名，未使用 Developer ID 签名，也未经过 Apple 公证。如果 macOS 阻止打开，请先确认下载来源，再参考 [Apple 的打开说明](https://support.apple.com/zh-cn/102445)。

## 功能

- 为不同 App 指定输入法或键盘布局。列表来自 macOS 已启用且可选取的输入源，不限于 ABC 或鼠须管；没有配置规则的 App 保持当前输入法。
- 在 Mac 上用全局快捷键启动应用程序、切到已打开的 App，或在访达中打开文件夹。当目标 App 已在前台时，再按一次它的快捷键可隐藏它。
- 显示自动切换输入法、通过快捷键打开 App 和打开文件夹的累计次数。
- 支持简体中文、繁体中文和英文，以及登录时自动启动。规则和统计保存在本机，不需要「辅助功能」权限。

## 如果切回 App 时输入法没有按规则切换

macOS 可以记住每份文稿上次使用的输入法。回到同一份文稿时，系统可能恢复之前的输入法，覆盖 KeyTandem 的 App 规则。

如果希望优先使用 KeyTandem 的规则，打开 **系统设置 → 键盘 → 文本输入 → 输入法旁的「编辑…」→ 所有输入法**，关闭「自动切换到文稿的输入法」。这不影响用 `Control–Space` 手动切换。参见 [Apple 的输入法设置说明](https://support.apple.com/zh-sg/guide/mac-help/mchl84525d76/mac)。

规则以 App 为单位，不区分网站或文稿。尚未逐一验证所有第三方输入法，快捷键检查也不一定能识别与其他工具的所有冲突。

## 构建与测试

在 Mac 上安装包含 Swift 6 的 Xcode 后运行：

```sh
./scripts/build-app.sh
swift test
```

构建产物位于 `dist/KeyTandem.app`，不会替换「应用程序」中已安装的版本。测试使用临时设置，不会切换实际的输入法或打开其他 App。问题反馈和日志收集方式见 [贡献指南](CONTRIBUTING.md)。

## 开发者

LonaHom · [GitHub](https://github.com/LONAHOM23) · [YouTube](https://www.youtube.com/@LonaHom) · [小红书](https://xhslink.cn/o/7ncB6esZNYj) · [Instagram](https://www.instagram.com/lonahom/)

## 许可证

KeyTandem 使用 [MIT 许可证](LICENSE)。
