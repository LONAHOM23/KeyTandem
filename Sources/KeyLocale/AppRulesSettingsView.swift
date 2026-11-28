import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AppRulesSettingsView: View {
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var store: RuleStore
    @ObservedObject var hotKeys: GlobalHotKeyManager
    @ObservedObject var presentation: SettingsPresentation
    @Binding var search: String
    let currentSource: () -> InputSourceDescriptor?
    @State private var shortcutFeedback: [String: AppText] = [:]
    @State private var addMessage: AppText?
    @State private var pendingRemoval: AppRule?

    private var visibleRules: [AppRule] {
        store.rules.filter {
            SettingsSearch.matches(search, values: [$0.applicationName, $0.applicationIdentifier])
        }
    }

    var body: some View {
        let visibleRules = visibleRules
        VStack(spacing: 0) {
            SettingsListActions(
                count: search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? L10n.text("\(store.rules.count) 個 App")
                    : L10n.text("\(visibleRules.count) / \(store.rules.count) 個 App")
            ) {
                Button(action: chooseApplications) {
                    Label(L10n.text("加入 App…"), systemImage: "plus")
                }
                .disabled(presentation.sources.isEmpty)
                Button(action: addCurrentApplication) {
                    Label(L10n.text("加入剛才的 App"), systemImage: "plus")
                }
                .disabled(presentation.sources.isEmpty || presentation.recentApplication?.bundleIdentifier == nil)
                .help(presentation.recentApplication?.localizedName ?? L10n.text("找不到目前 App"))
            }

            if presentation.sources.isEmpty {
                SettingsRowStatus(message: "沒有可用的輸入法，請先在 macOS 設定中加入。", isError: true)
                    .padding(.horizontal, SettingsLayout.rowPadding)
                    .padding(.bottom, 10)
            } else if let addMessage {
                Text(addMessage.localized)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsLayout.rowPadding)
                    .padding(.bottom, 10)
            }

            SettingsTable {
                columnHeaders
            } content: {
                ForEach(visibleRules) { rule in
                    ruleRow(rule)
                    if rule.id != visibleRules.last?.id { Divider() }
                }
            }
            .overlay {
                if visibleRules.isEmpty {
                    SettingsEmptyState(
                        symbol: store.rules.isEmpty ? "app.badge" : "magnifyingglass",
                        title: store.rules.isEmpty ? L10n.text("尚無 App 規則") : L10n.text("找不到符合的 App"),
                        detail: store.rules.isEmpty ? L10n.text("加入 App，設定輸入法與開啟快捷鍵。") : L10n.text("試試其他名稱，或清除搜尋。")
                    )
                    .padding(.top, SettingsLayout.headerHeight)
                    .allowsHitTesting(false)
                }
            }
        }
        .alert(L10n.text("移除 App 規則？"), isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { rule in
            Button(L10n.text("移除"), role: .destructive) {
                store.remove(applicationIdentifier: rule.applicationIdentifier)
                shortcutFeedback.removeValue(forKey: rule.applicationIdentifier)
                pendingRemoval = nil
            }
            Button(L10n.text("取消"), role: .cancel) { pendingRemoval = nil }
        } message: { rule in
            Text(L10n.text("只會移除「\(rule.applicationName)」的設定，不會刪除 App。"))
        }
    }

    private var columnHeaders: some View {
        HStack(spacing: SettingsLayout.spacing) {
            Text(L10n.text("啟用")).frame(width: SettingsLayout.enabledWidth)
            Text("App")
                .padding(.leading, SettingsLayout.iconSize + SettingsLayout.nameSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(L10n.text("自動輸入法")).frame(width: SettingsLayout.inputWidth)
            SettingsShortcutColumnTitle()
            Color.clear.frame(width: SettingsLayout.actionsWidth, height: 1)
        }
    }

    private func ruleRow(_ rule: AppRule) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: SettingsLayout.spacing) {
                Toggle(L10n.text("啟用「\(rule.applicationName)」"), isOn: Binding(
                    get: { rule.enabled },
                    set: { store.setEnabled($0, for: rule.applicationIdentifier) }
                ))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .frame(width: SettingsLayout.enabledWidth)
                .help(L10n.text("啟用此 App 的輸入法規則與快捷鍵"))

                HStack(spacing: SettingsLayout.nameSpacing) {
                    applicationIcon(for: rule.applicationIdentifier)
                        .resizable()
                        .scaledToFit()
                        .frame(width: SettingsLayout.iconSize, height: SettingsLayout.iconSize)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(rule.applicationName)
                            .font(.system(size: 15, weight: .medium))
                            .lineLimit(1)
                        if !rule.enabled {
                            Text(L10n.text("已停用"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .help(rule.applicationName + "\n" + rule.applicationIdentifier)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Picker(L10n.text("「\(rule.applicationName)」的輸入法"), selection: Binding(
                    get: { rule.inputSourceID },
                    set: { store.setInputSource($0, for: rule.applicationIdentifier) }
                )) {
                    if !presentation.sources.contains(where: { $0.id == rule.inputSourceID }) {
                        Text(L10n.text("不可用：\(rule.inputSourceID)")).tag(rule.inputSourceID)
                    }
                    ForEach(presentation.sources) { source in
                        Text(source.name).tag(source.id)
                    }
                }
                .labelsHidden()
                .frame(width: SettingsLayout.inputWidth)

                ShortcutField(
                    shortcut: rule.shortcut,
                    targetName: rule.applicationName,
                    onChange: { updateShortcut($0, for: rule) },
                    onError: { shortcutFeedback[rule.applicationIdentifier] = $0 }
                )

                Button {
                    pendingRemoval = rule
                } label: {
                    Image(systemName: "trash")
                        .frame(width: SettingsLayout.actionWidth, height: SettingsLayout.actionHeight)
                }
                .buttonStyle(.borderless)
                .help(L10n.text("刪除規則"))
                .accessibilityLabel(L10n.text("移除「\(rule.applicationName)」的規則"))
                .frame(width: SettingsLayout.actionsWidth, alignment: .trailing)
            }
            .frame(minHeight: 38)

            if let status = shortcutStatus(for: rule) {
                SettingsRowStatus(message: status.message, isError: status.isError)
                    .padding(.leading, SettingsLayout.enabledWidth + SettingsLayout.spacing)
            }
        }
        .padding(.horizontal, SettingsLayout.rowPadding)
        .padding(.vertical, 10)
    }

    private func chooseApplications() {
        let panel = NSOpenPanel()
        panel.title = L10n.text("選擇要加入的 App")
        panel.prompt = L10n.text("加入")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        guard panel.runModal() == .OK else { return }
        guard let sourceID = currentSource()?.id ?? presentation.sources.first?.id else {
            addMessage = "沒有可用的輸入法，請先在 macOS 設定中加入。"
            return
        }
        var added = 0
        var skipped = 0
        var invalid = 0
        var selectedSelf = false
        for url in panel.urls {
            guard let bundle = Bundle(url: url), let identifier = bundle.bundleIdentifier else {
                invalid += 1
                continue
            }
            if identifier == (Bundle.main.bundleIdentifier ?? "local.omnivorous.KeyLocale") {
                selectedSelf = true
                continue
            }
            guard store.rule(for: identifier) == nil else {
                skipped += 1
                continue
            }
            let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                ?? url.deletingPathExtension().lastPathComponent
            store.upsert(AppRule(applicationIdentifier: identifier, applicationName: name, inputSourceID: sourceID, enabled: true))
            guard store.errorMessage == nil else { return }
            added += 1
        }
        search = ""
        let summary: AppText = "已加入 \(added) 個 App，略過 \(skipped) 個已有規則"
        let result: AppText = invalid > 0 ? "\(summary)；\(invalid) 個項目不是有效的 App" : summary
        let selfNotice: AppText = "KeyTandem 本身不需要加入輸入法規則。"
        addMessage = selectedSelf ? "\(result)\n\(selfNotice)" : result
    }

    private func addCurrentApplication() {
        guard let app = presentation.recentApplication,
              let identifier = app.bundleIdentifier,
              let source = currentSource() else {
            addMessage = "找不到目前 App 或輸入法，請先切換到要加入的 App。"
            return
        }
        let name = app.localizedName ?? identifier
        store.rememberInputSource(source.id, for: identifier, applicationName: name)
        guard store.errorMessage == nil else { return }
        search = ""
        addMessage = "已設定「\(name)」的輸入法"
    }

    private func updateShortcut(_ shortcut: GlobalShortcut?, for rule: AppRule) {
        guard let shortcut else {
            shortcutFeedback.removeValue(forKey: rule.applicationIdentifier)
            store.setShortcut(nil, for: rule.applicationIdentifier)
            return
        }
        switch hotKeys.availability(of: shortcut, excludingApplication: rule.applicationIdentifier) {
        case .available:
            shortcutFeedback.removeValue(forKey: rule.applicationIdentifier)
            store.setShortcut(shortcut, for: rule.applicationIdentifier)
        case .unavailable(let message):
            shortcutFeedback[rule.applicationIdentifier] = message
        }
    }

    private func shortcutStatus(for rule: AppRule) -> (message: AppText, isError: Bool)? {
        if let feedback = shortcutFeedback[rule.applicationIdentifier] { return (feedback, true) }
        guard rule.shortcut != nil, rule.enabled else { return nil }
        switch hotKeys.applicationRegistrationStates[rule.applicationIdentifier] {
        case .active: return nil
        case .unavailable(let message): return (message, true)
        case nil: return ("啟用中…", false)
        }
    }

    private func applicationIcon(for bundleIdentifier: String) -> Image {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
        }
        return Image(systemName: "app")
    }
}
