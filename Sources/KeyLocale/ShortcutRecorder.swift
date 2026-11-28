import AppKit
import SwiftUI

struct ShortcutRecorder: NSViewRepresentable {
    @ObservedObject private var language = LanguageSettings.shared
    let shortcut: GlobalShortcut?
    let onChange: (GlobalShortcut?) -> Void
    let onError: (AppText) -> Void

    func makeNSView(context: Context) -> ShortcutRecorderButton {
        let button = ShortcutRecorderButton()
        button.onChange = onChange
        button.onError = onError
        button.shortcut = shortcut
        return button
    }

    func updateNSView(_ button: ShortcutRecorderButton, context: Context) {
        button.onChange = onChange
        button.onError = onError
        button.refreshLocalization()
        if !button.isRecording {
            button.shortcut = shortcut
        }
    }
}

final class ShortcutRecorderButton: NSButton {
    var shortcut: GlobalShortcut? {
        didSet { updateTitle() }
    }
    var onChange: ((GlobalShortcut?) -> Void)?
    var onError: ((AppText) -> Void)?
    private(set) var isRecording = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        bezelStyle = .rounded
        controlSize = .large
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(beginRecording)
        toolTip = L10n.text("點一下後按快捷鍵；Delete 可清除，Esc 可取消")
        updateTitle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    @objc private func beginRecording() {
        isRecording = true
        title = L10n.text("請按快捷鍵…")
        window?.makeFirstResponder(self)
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        if event.keyCode == 53 {
            finishRecording()
            return
        }
        if event.keyCode == 51 || event.keyCode == 117 {
            onChange?(nil)
            finishRecording()
            return
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var modifiers = Set<GlobalShortcut.Modifier>()
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }

        guard !modifiers.isEmpty else {
            onError?("請至少搭配 Control、Option、Shift 或 Command")
            NSSound.beep()
            return
        }
        guard modifiers != [.control] else {
            onError?("單獨 Control 可能被目前 App 當成文字指令，請再搭配 Option 或 Command")
            NSSound.beep()
            return
        }
        guard let key = Self.keyName(for: event) else {
            onError?("這個按鍵目前不支援，請改用字母、數字或常用按鍵")
            NSSound.beep()
            return
        }

        onChange?(GlobalShortcut(
            keyCode: UInt32(event.keyCode),
            key: key,
            modifiers: modifiers
        ))
        finishRecording()
    }

    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        if result, isRecording {
            finishRecording()
        }
        return result
    }

    private func finishRecording() {
        isRecording = false
        updateTitle()
    }

    func refreshLocalization() {
        toolTip = L10n.text("點一下後按快捷鍵；Delete 可清除，Esc 可取消")
        if isRecording {
            title = L10n.text("請按快捷鍵…")
        } else {
            updateTitle()
        }
    }

    private func updateTitle() {
        title = shortcut?.displayName ?? L10n.text("設定快捷鍵")
    }

    private static func keyName(for event: NSEvent) -> String? {
        let namedKeys: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "Home", 119: "End", 116: "Page Up", 121: "Page Down"
        ]
        if let named = namedKeys[event.keyCode] {
            return named
        }

        guard let characters = event.charactersIgnoringModifiers?.uppercased(),
              characters.count == 1,
              let scalar = characters.unicodeScalars.first,
              !CharacterSet.controlCharacters.contains(scalar) else {
            return nil
        }
        return characters
    }
}
