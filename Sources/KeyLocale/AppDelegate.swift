import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let inputSources = InputSourceManager()
    private let store = RuleStore()
    private let folderStore = FolderShortcutStore()
    private let loginItems = LoginItemManager()
    private let statistics = SwitchStatistics()

    private var engine: SwitchEngine!
    private var hotKeys: GlobalHotKeyManager!
    private var settingsController: SettingsWindowController!
    private var statusItem: NSStatusItem!
    private var languageObserver: NSObjectProtocol?
    private let menu = NSMenu()
    private var lastApplicationShortcutTrigger: (identifier: String, time: TimeInterval)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        let ownIdentifier = Bundle.main.bundleIdentifier ?? "local.omnivorous.KeyLocale"
        engine = SwitchEngine(
            store: store,
            inputSources: inputSources,
            statistics: statistics,
            ownBundleIdentifier: ownIdentifier
        )
        hotKeys = GlobalHotKeyManager(store: store, folderStore: folderStore)
        hotKeys.onTriggerApplication = { [weak self] applicationIdentifier in
            self?.toggleApplication(bundleIdentifier: applicationIdentifier)
        }
        hotKeys.onTriggerFolder = { [weak self] id in
            self?.openFolder(id: id)
        }
        settingsController = SettingsWindowController(
            store: store,
            folderStore: folderStore,
            inputSources: inputSources,
            hotKeys: hotKeys,
            engine: engine,
            statistics: statistics
        )
        configureMainMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "KeyLocaleStatusItem"
        statusItem.isVisible = true
        statusItem.button?.image = NSImage(
            systemSymbolName: "keyboard.badge.ellipsis",
            accessibilityDescription: "KeyTandem"
        )
        statusItem.button?.image?.isTemplate = true
        statusItem.menu = menu
        menu.delegate = self

        engine.onStatusChange = { [weak self] status in
            self?.statusItem.button?.toolTip = status.text.localized
        }
        languageObserver = NotificationCenter.default.addObserver(
            forName: .keyLocaleLanguageDidChange, object: LanguageSettings.shared, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.configureMainMenu()
                self.settingsController.refreshToolbarLabels()
                self.rebuildMenu()
                self.statusItem.button?.toolTip = self.engine.status.text.localized
            }
        }
        hotKeys.start()
        engine.start()

        if defaults.object(forKey: "LaunchAtLoginEnabled") == nil {
            defaults.set(true, forKey: "LaunchAtLoginEnabled")
        }
        if defaults.bool(forKey: "LaunchAtLoginEnabled") && loginItems.status == .notRegistered {
            _ = loginItems.setEnabled(true)
        }

    }

    func applicationWillTerminate(_ notification: Notification) {
        if let languageObserver {
            NotificationCenter.default.removeObserver(languageObserver)
        }
        hotKeys.stop()
        engine.stop()
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        settingsController.present()
        return true
    }

    func menuWillOpen(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func configureMainMenu() {
        let mainMenu = NSMenu()

        let applicationMenuItem = NSMenuItem()
        let applicationMenu = NSMenu(title: "KeyTandem")
        let quitItem = NSMenuItem(
            title: L10n.text("結束 KeyTandem"),
            action: #selector(quitApplication),
            keyEquivalent: "q"
        )
        quitItem.target = self
        applicationMenu.addItem(quitItem)
        applicationMenuItem.submenu = applicationMenu
        mainMenu.addItem(applicationMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: L10n.text("視窗"))
        let closeItem = NSMenuItem(
            title: L10n.text("關閉視窗"),
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenu.addItem(closeItem)
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        if store.errorMessage != nil || folderStore.errorMessage != nil {
            let error = NSMenuItem(title: L10n.text("設定讀寫失敗：查看詳情…"), action: #selector(openSettings), keyEquivalent: "")
            error.target = self
            menu.addItem(error)
            menu.addItem(.separator())
        }

        let status = NSMenuItem(title: engine.status.text.localized, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        let count = NSMenuItem(
            title: L10n.text("累計自動切換：\(statistics.automaticSwitchCount) 次"),
            action: nil,
            keyEquivalent: ""
        )
        count.isEnabled = false
        menu.addItem(count)

        let applicationCount = NSMenuItem(
            title: L10n.text("累計快捷開啟 App：\(statistics.applicationOpenCount) 次"),
            action: nil,
            keyEquivalent: ""
        )
        applicationCount.isEnabled = false
        menu.addItem(applicationCount)

        let folderCount = NSMenuItem(
            title: L10n.text("累計快捷開啟資料夾：\(statistics.folderOpenCount) 次"),
            action: nil,
            keyEquivalent: ""
        )
        folderCount.isEnabled = false
        menu.addItem(folderCount)

        menu.addItem(.separator())
        addCurrentApplicationActions()
        menu.addItem(.separator())

        let rulesMenu = NSMenu()
        if store.rules.isEmpty {
            let empty = NSMenuItem(title: L10n.text("尚無規則"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            rulesMenu.addItem(empty)
        } else {
            for rule in store.rules {
                let sourceName = inputSources.enabledSources().first(where: { $0.id == rule.inputSourceID })?.name
                    ?? rule.inputSourceID
                let item = NSMenuItem(
                    title: "\(rule.applicationName) → \(sourceName)",
                    action: #selector(toggleRule(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = rule.applicationIdentifier
                item.state = rule.enabled ? .on : .off
                rulesMenu.addItem(item)
            }
        }
        let rulesItem = NSMenuItem(title: L10n.text("規則"), action: nil, keyEquivalent: "")
        rulesItem.submenu = rulesMenu
        menu.addItem(rulesItem)

        let settings = NSMenuItem(title: L10n.text("管理規則…"), action: #selector(openSettings), keyEquivalent: "")
        settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        settings.image?.isTemplate = true
        settings.target = self
        menu.addItem(settings)

        let launchStatus = loginItems.status
        let awaitingApproval = launchStatus == .requiresApproval
        let launch = NSMenuItem(
            title: awaitingApproval ? L10n.text("登入時自動啟動（等待系統批准）") : L10n.text("登入時自動啟動"),
            action: #selector(toggleLaunchAtLogin), keyEquivalent: ""
        )
        launch.target = self
        launch.state = awaitingApproval ? .mixed : (launchStatus == .enabled ? .on : .off)
        let launchSymbol = awaitingApproval ? "minus" : (launchStatus == .enabled ? "checkmark" : nil)
        if let launchSymbol, let image = NSImage(systemSymbolName: launchSymbol, accessibilityDescription: nil) {
            image.isTemplate = true
            launch.image = image
            // Keep the native menu state, but draw the mark in the image column.
            let stateImage = awaitingApproval ? launch.mixedStateImage : launch.onStateImage
            let emptyMark = NSImage(size: stateImage?.size ?? NSSize(width: 12, height: 12), flipped: false) { _ in true }
            if awaitingApproval {
                launch.mixedStateImage = emptyMark
            } else {
                launch.onStateImage = emptyMark
            }
        }
        menu.addItem(launch)
        if awaitingApproval || launchStatus == .notFound || loginItems.errorMessage != nil {
            let settings = NSMenuItem(title: L10n.text("打開登入項目設定…"), action: #selector(openLoginItemSettings), keyEquivalent: "")
            settings.target = self
            menu.addItem(settings)
        }
        if let message = loginItems.errorMessage {
            let error = NSMenuItem(title: message.localized, action: nil, keyEquivalent: "")
            error.isEnabled = false
            menu.addItem(error)
        }

        menu.addItem(.separator())
        let quit = NSMenuItem(title: L10n.text("結束 KeyTandem"), action: #selector(quitApplication), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func addCurrentApplicationActions() {
        guard let application = engine.lastExternalApplication,
              let identifier = application.bundleIdentifier else {
            let unavailable = NSMenuItem(title: L10n.text("找不到目前 App"), action: nil, keyEquivalent: "")
            unavailable.isEnabled = false
            menu.addItem(unavailable)
            return
        }

        let applicationName = application.localizedName ?? identifier
        if let currentSource = inputSources.currentSource() {
            let remember = NSMenuItem(
                title: L10n.text("將「\(applicationName)」設為「\(currentSource.name)」"),
                action: #selector(rememberCurrentInput(_:)),
                keyEquivalent: ""
            )
            remember.target = self
            remember.representedObject = identifier
            menu.addItem(remember)
        }

        let sourceMenu = NSMenu()
        for source in inputSources.enabledSources() {
            let item = NSMenuItem(title: source.name, action: #selector(selectInputForCurrentApplication(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = RuleSelection(
                applicationIdentifier: identifier,
                applicationName: applicationName,
                sourceID: source.id
            )
            if store.rule(for: identifier)?.inputSourceID == source.id {
                item.state = .on
            }
            sourceMenu.addItem(item)
        }
        let choose = NSMenuItem(title: L10n.text("指定「\(applicationName)」的輸入法"), action: nil, keyEquivalent: "")
        choose.submenu = sourceMenu
        menu.addItem(choose)
    }

    @objc private func rememberCurrentInput(_ sender: NSMenuItem) {
        guard let identifier = sender.representedObject as? String,
              let application = engine.lastExternalApplication,
              application.bundleIdentifier == identifier,
              let source = inputSources.currentSource() else {
            return
        }
        store.rememberInputSource(source.id, for: identifier, applicationName: application.localizedName ?? identifier)
        showStorageErrorIfNeeded()
    }

    @objc private func selectInputForCurrentApplication(_ sender: NSMenuItem) {
        guard let selection = sender.representedObject as? RuleSelection else { return }
        store.rememberInputSource(
            selection.sourceID,
            for: selection.applicationIdentifier,
            applicationName: selection.applicationName
        )
        showStorageErrorIfNeeded()
    }

    @objc private func toggleRule(_ sender: NSMenuItem) {
        guard let identifier = sender.representedObject as? String,
              let rule = store.rule(for: identifier) else {
            return
        }
        store.setEnabled(!rule.enabled, for: identifier)
        showStorageErrorIfNeeded()
    }

    private func showStorageErrorIfNeeded() {
        if store.errorMessage != nil || folderStore.errorMessage != nil {
            settingsController.present()
        }
    }

    @objc private func openSettings() {
        settingsController.present()
    }

    @objc private func toggleLaunchAtLogin() {
        let requestedState = !loginItems.isRegistered
        if loginItems.setEnabled(requestedState) {
            UserDefaults.standard.set(requestedState, forKey: "LaunchAtLoginEnabled")
        }
    }

    @objc private func openLoginItemSettings() {
        loginItems.openSettings()
    }

    @objc private func quitApplication() {
        NSApp.terminate(nil)
    }

    private func toggleApplication(bundleIdentifier: String) {
        let now = ProcessInfo.processInfo.systemUptime
        if let lastTrigger = lastApplicationShortcutTrigger,
           lastTrigger.identifier == bundleIdentifier,
           now - lastTrigger.time < 0.25 {
            return
        }
        lastApplicationShortcutTrigger = (bundleIdentifier, now)

        if let frontmostApplication = NSWorkspace.shared.frontmostApplication,
           frontmostApplication.bundleIdentifier == bundleIdentifier {
            frontmostApplication.hide()
            return
        }

        guard let applicationURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleIdentifier
        ) else {
            NSSound.beep()
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(
            at: applicationURL,
            configuration: configuration,
            completionHandler: { [weak self] application, error in
                guard application != nil, error == nil else { return }
                DispatchQueue.main.async {
                    self?.statistics.recordApplicationOpen()
                }
            }
        )
    }

    private func openFolder(id: UUID) {
        folderStore.refreshLocations()
        guard let url = folderStore.resolvedURL(for: id) else {
            NSSound.beep()
            return
        }
        if NSWorkspace.shared.open(url) {
            statistics.recordFolderOpen()
        }
    }
}

private final class RuleSelection: NSObject {
    let applicationIdentifier: String
    let applicationName: String
    let sourceID: String

    init(applicationIdentifier: String, applicationName: String, sourceID: String) {
        self.applicationIdentifier = applicationIdentifier
        self.applicationName = applicationName
        self.sourceID = sourceID
    }
}
