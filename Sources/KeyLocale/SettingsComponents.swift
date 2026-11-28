import AppKit
import SwiftUI

enum SettingsLayout {
    static let spacing: CGFloat = 12
    static let enabledWidth: CGFloat = 28
    static let iconSize: CGFloat = 32
    static let nameSpacing: CGFloat = 10
    static let inputWidth: CGFloat = 172
    static let shortcutWidth: CGFloat = 180
    static let shortcutButtonWidth: CGFloat = 144
    static let shortcutClearWidth: CGFloat = 20
    static let shortcutSpacing: CGFloat = 8
    static let actionsWidth: CGFloat = 64
    static let actionWidth: CGFloat = 26
    static let actionHeight: CGFloat = 28
    static let rowPadding: CGFloat = 24
    static let headerHeight: CGFloat = 38
}

struct SettingsListActions<Actions: View>: View {
    let count: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(spacing: SettingsLayout.spacing) {
            Text(count)
                .font(.callout.weight(.semibold))
            Spacer(minLength: 0)
            HStack(spacing: SettingsLayout.spacing, content: actions)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .fixedSize()
        }
        .padding(.horizontal, SettingsLayout.rowPadding)
        .frame(minHeight: 62)
    }
}

struct SettingsShortcutColumnTitle: View {
    @ObservedObject private var language = LanguageSettings.shared

    var body: some View {
        Text(L10n.text("開啟快捷鍵"))
            .frame(width: SettingsLayout.shortcutButtonWidth)
            .padding(.trailing, SettingsLayout.shortcutSpacing + SettingsLayout.shortcutClearWidth)
            .frame(width: SettingsLayout.shortcutWidth)
    }
}

private struct SettingsTranslucentBackdropKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var settingsHasTranslucentBackdrop: Bool {
        get { self[SettingsTranslucentBackdropKey.self] }
        set { self[SettingsTranslucentBackdropKey.self] = newValue }
    }
}

struct SettingsTable<Header: View, Content: View>: View {
    @Environment(\.settingsHasTranslucentBackdrop) private var hasTranslucentBackdrop
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    content()
                } header: {
                    VStack(spacing: 0) {
                        header()
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, SettingsLayout.rowPadding)
                            .frame(height: SettingsLayout.headerHeight)
                            .background(Color.primary.opacity(0.035))
                            .background {
                                if hasTranslucentBackdrop {
                                    // Keep the pinned labels readable over scrolling rows.
                                    Rectangle().fill(.thickMaterial)
                                } else {
                                    Color(nsColor: .windowBackgroundColor)
                                }
                            }
                        Divider()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(hasTranslucentBackdrop ? Color.clear : Color(nsColor: .textBackgroundColor))
        .overlay(alignment: .top) { Divider().allowsHitTesting(false) }
    }
}

struct SettingsEmptyState: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ShortcutField: View {
    @ObservedObject private var language = LanguageSettings.shared
    let shortcut: GlobalShortcut?
    let targetName: String
    let onChange: (GlobalShortcut?) -> Void
    let onError: (AppText) -> Void

    var body: some View {
        HStack(spacing: SettingsLayout.shortcutSpacing) {
            ShortcutRecorder(shortcut: shortcut, onChange: onChange, onError: onError)
                .frame(width: SettingsLayout.shortcutButtonWidth, height: 30)
                .accessibilityLabel(L10n.text("「\(targetName)」的快捷鍵"))
            Group {
                if shortcut != nil {
                    Button {
                        onChange(nil)
                    } label: {
                        Image(systemName: "xmark.circle")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help(L10n.text("清除快捷鍵"))
                    .accessibilityLabel(L10n.text("清除「\(targetName)」的快捷鍵"))
                } else {
                    Color.clear
                }
            }
            .frame(width: SettingsLayout.shortcutClearWidth, height: 24)
        }
        .frame(width: SettingsLayout.shortcutWidth)
    }
}

struct SettingsRowStatus: View {
    @ObservedObject private var language = LanguageSettings.shared
    let message: AppText
    let isError: Bool

    var body: some View {
        Label(message.localized, systemImage: isError ? "exclamationmark.circle" : "clock")
            .font(.callout)
            .foregroundStyle(isError ? Color.red : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum SettingsSearch {
    static func matches(_ query: String, values: [String]) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        return terms.allSatisfy { term in
            values.contains { $0.localizedStandardContains(String(term)) }
        }
    }
}
