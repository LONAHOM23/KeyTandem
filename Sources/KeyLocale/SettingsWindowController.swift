import AppKit
import SwiftUI

@MainActor
final class SettingsPresentation: ObservableObject {
    @Published var sources: [InputSourceDescriptor] = []
    @Published var recentApplication: NSRunningApplication?
}

@MainActor
enum SettingsWindowBackdrop {
    static func install(_ content: NSView, in window: NSWindow) {
        guard let contentGuide = window.contentLayoutGuide as? NSLayoutGuide else {
            window.contentView = content
            return
        }
        let frame = window.frame
        let minSize = window.minSize
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear

        let backdrop = NSVisualEffectView()
        backdrop.material = .underWindowBackground
        backdrop.blendingMode = .behindWindow
        window.contentView = backdrop
        content.translatesAutoresizingMaskIntoConstraints = false
        backdrop.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: backdrop.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: backdrop.trailingAnchor),
            content.topAnchor.constraint(equalTo: contentGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: backdrop.bottomAnchor),
        ])
        // Preserve the frame and minimum size when extending the backdrop to the titlebar.
        window.minSize = minSize
        window.setFrame(frame, display: false)
    }
}

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let store: RuleStore
    private let folderStore: FolderShortcutStore
    private let inputSources: InputSourceManager
    private let hotKeys: GlobalHotKeyManager
    private let statistics: SwitchStatistics
    private let presentation = SettingsPresentation()
    private let navigation: SettingsNavigation
    private let settingsToolbar: SettingsToolbar
    private var didPrepareWindowContent = false
    private weak var engine: SwitchEngine?

    init(
        store: RuleStore,
        folderStore: FolderShortcutStore,
        inputSources: InputSourceManager,
        hotKeys: GlobalHotKeyManager,
        engine: SwitchEngine,
        statistics: SwitchStatistics
    ) {
        self.store = store
        self.folderStore = folderStore
        self.inputSources = inputSources
        self.hotKeys = hotKeys
        self.engine = engine
        self.statistics = statistics
        let navigation = SettingsNavigation()
        self.navigation = navigation
        self.settingsToolbar = SettingsToolbar(navigation: navigation)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 940, height: 580),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "KeyTandem"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        settingsToolbar.install(in: window)
        window.contentMinSize = NSSize(width: 780, height: 460)
        if !window.setFrameUsingName("KeyLocaleSettings") {
            window.center()
        }
        window.setFrameAutosaveName("KeyLocaleSettings")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        // The view is retained; end shortcut recording before hiding the window.
        window?.makeFirstResponder(nil)
    }

    func refreshToolbarLabels() {
        if let toolbar = window?.toolbar {
            settingsToolbar.refreshLabels(in: toolbar)
        }
    }

    func present() {
        guard let window else { return }
        prepareWindowContent()
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func prepareWindowContent() {
        guard let window else { return }
        refreshPresentation()
        // Reuse the hosting view so reopening does not reset the page or search.
        guard !didPrepareWindowContent else { return }
        let view = SettingsView(
            store: store,
            folderStore: folderStore,
            hotKeys: hotKeys,
            statistics: statistics,
            presentation: presentation,
            navigation: navigation,
            currentSource: { [weak inputSources] in inputSources?.currentSource() },
            refresh: { [weak self] in self?.refreshPresentation() }
        )
        let content = NSHostingView(rootView: view.environment(\.settingsHasTranslucentBackdrop, true))
        SettingsWindowBackdrop.install(content, in: window)
        didPrepareWindowContent = true
    }

    private func refreshPresentation() {
        folderStore.refreshLocations()
        presentation.sources = inputSources.enabledSources()
        presentation.recentApplication = engine?.lastExternalApplication
    }
}

private struct SettingsView: View {
    @Environment(\.settingsHasTranslucentBackdrop) private var hasTranslucentBackdrop
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var store: RuleStore
    @ObservedObject var folderStore: FolderShortcutStore
    @ObservedObject var hotKeys: GlobalHotKeyManager
    @ObservedObject var statistics: SwitchStatistics
    @ObservedObject var presentation: SettingsPresentation
    @ObservedObject var navigation: SettingsNavigation
    let currentSource: () -> InputSourceDescriptor?
    let refresh: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let message = store.errorMessage {
                storageError(message, retry: store.reload)
            }
            if let message = folderStore.errorMessage {
                storageError(message, retry: folderStore.reload)
            }

            Group {
                switch navigation.section {
                case .applications:
                    AppRulesSettingsView(
                        store: store,
                        hotKeys: hotKeys,
                        presentation: presentation,
                        search: $navigation.appSearch,
                        currentSource: currentSource
                    )
                case .folders:
                    FolderShortcutSettingsView(store: folderStore, hotKeys: hotKeys, search: $navigation.folderSearch)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .layoutPriority(1)

            Divider()
            HStack(spacing: 16) {
                StatisticsSummaryView(statistics: statistics)
                Spacer(minLength: 0)
                developerLink
            }
            .padding(.horizontal, SettingsLayout.rowPadding)
            .frame(minHeight: 48)
        }
        .frame(minWidth: 780, minHeight: 460)
        .background(hasTranslucentBackdrop ? Color.clear : Color(nsColor: .windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
    }

    private var developerLink: some View {
        Link(destination: language.language.developerProfileURL) {
            HStack(spacing: 4) {
                Text(L10n.text("開發者")).underline()
                Image(systemName: "arrow.up.right")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(Color.accentColor)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .fixedSize()
    }

    private func storageError(_ message: AppText, retry: @escaping () -> Void) -> some View {
        HStack(alignment: .top) {
            Label(message.rendered(in: language.language), systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.red)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(L10n.text("重新讀取"), action: retry)
        }
        .padding(12)
        .background(Color.red.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, SettingsLayout.rowPadding)
        .padding(.top, 10)
    }
}

private struct StatisticsSummaryView: View {
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var statistics: SwitchStatistics

    var body: some View {
        HStack(spacing: 14) {
            Text(L10n.text("累計使用"))
                .font(.caption)
                .fontWeight(.semibold)
            metricDivider
            metric(title: L10n.text("輸入法切換"), count: statistics.automaticSwitchCount)
            metricDivider
            metric(title: L10n.text("App 開啟"), count: statistics.applicationOpenCount)
            metricDivider
            metric(title: L10n.text("資料夾開啟"), count: statistics.folderOpenCount)
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.text("使用統計"))
    }

    private var metricDivider: some View {
        Divider().frame(height: 14).accessibilityHidden(true)
    }

    private func metric(title: String, count: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(L10n.text("\(count.formatted()) 次"))
                .font(.callout.weight(.medium))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
