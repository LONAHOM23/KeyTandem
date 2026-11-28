import AppKit
import Carbon.HIToolbox
import Combine
import Foundation

@MainActor
final class GlobalHotKeyManager: ObservableObject {
    enum RegistrationState: Equatable {
        case active
        case unavailable(AppText)
    }

    enum Availability: Equatable {
        case available
        case unavailable(AppText)
    }

    @Published private(set) var applicationRegistrationStates: [String: RegistrationState] = [:]
    @Published private(set) var folderRegistrationStates: [UUID: RegistrationState] = [:]

    var onTriggerApplication: ((String) -> Void)?
    var onTriggerFolder: ((UUID) -> Void)?

    private enum Target: Hashable {
        case application(String)
        case folder(UUID)
    }

    private struct Registration {
        let reference: EventHotKeyRef
        let identifier: UInt32
        let shortcut: GlobalShortcut
    }

    private struct DesiredRegistration {
        let target: Target
        let shortcut: GlobalShortcut
        let displayName: String
    }

    private let store: RuleStore
    private let folderStore: FolderShortcutStore
    private let workspaceCenter: NotificationCenter
    private var registrations: [Target: Registration] = [:]
    private var identifiers: [UInt32: Target] = [:]
    private var eventHandler: EventHandlerRef?
    private var rulesObserver: NSObjectProtocol?
    private var foldersObserver: NSObjectProtocol?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var recoveryTimer: Timer?
    private var recoveryObserver: NSObjectProtocol?
    private var nextIdentifier: UInt32 = 1

    private static let signature: OSType = 0x4B4C484B // KLHK

    init(
        store: RuleStore,
        folderStore: FolderShortcutStore,
        workspaceCenter: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.store = store
        self.folderStore = folderStore
        self.workspaceCenter = workspaceCenter
    }

    func start() {
        guard eventHandler == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.eventHandlerCallback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
        guard status == noErr else {
            setAllEnabledShortcutsUnavailable("無法啟用全域快捷鍵（\(status)）")
            return
        }

        rulesObserver = NotificationCenter.default.addObserver(
            forName: .keyLocaleRulesDidChange,
            object: store,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.synchronizeRegistrations()
            }
        }
        foldersObserver = NotificationCenter.default.addObserver(
            forName: .keyLocaleFolderShortcutsDidChange,
            object: folderStore,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.synchronizeRegistrations()
            }
        }
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didWakeNotification] {
            workspaceObservers.append(workspaceCenter.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.synchronizeRegistrations() }
            })
        }
        synchronizeRegistrations()
    }

    func stop() {
        if let rulesObserver {
            NotificationCenter.default.removeObserver(rulesObserver)
        }
        if let foldersObserver {
            NotificationCenter.default.removeObserver(foldersObserver)
        }
        rulesObserver = nil
        foldersObserver = nil
        workspaceObservers.forEach { workspaceCenter.removeObserver($0) }
        workspaceObservers.removeAll()
        updateRecoveryTimer(needed: false)

        for registration in registrations.values {
            UnregisterEventHotKey(registration.reference)
        }
        registrations.removeAll()
        identifiers.removeAll()

        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
        eventHandler = nil
        publishRegistrationStates(applications: [:], folders: [:])
    }

    func availability(
        of shortcut: GlobalShortcut,
        excludingApplication applicationIdentifier: String
    ) -> Availability {
        availability(of: shortcut, excluding: .application(applicationIdentifier))
    }

    func availability(of shortcut: GlobalShortcut, excludingFolder id: UUID) -> Availability {
        availability(of: shortcut, excluding: .folder(id))
    }

    private func availability(of shortcut: GlobalShortcut, excluding target: Target) -> Availability {
        if let duplicate = allConfiguredShortcuts().first(where: {
            $0.target != target && $0.shortcut == shortcut
        }) {
            return .unavailable("已由「\(duplicate.displayName)」使用")
        }

        if registrations[target]?.shortcut == shortcut {
            return .available
        }

        var temporaryReference: EventHotKeyRef?
        let temporaryID = EventHotKeyID(signature: Self.signature, id: UInt32.max)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            carbonModifiers(for: shortcut),
            temporaryID,
            GetApplicationEventTarget(),
            0,
            &temporaryReference
        )
        if status == noErr, let temporaryReference {
            UnregisterEventHotKey(temporaryReference)
            return .available
        }
        if status == eventHotKeyExistsErr {
            return .unavailable("已被 macOS 或其他 App 佔用")
        }
        return .unavailable("無法註冊這組快捷鍵（\(status)）")
    }

    private func updateRecoveryTimer(needed: Bool) {
        guard needed else {
            recoveryTimer?.invalidate()
            recoveryTimer = nil
            if let recoveryObserver { workspaceCenter.removeObserver(recoveryObserver) }
            recoveryObserver = nil
            return
        }
        guard recoveryTimer == nil else { return }
        recoveryObserver = workspaceCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.synchronizeRegistrations() }
        }
        // A key can be released without its owner quitting, and a folder can
        // reappear on the same volume. Neither case guarantees a workspace event.
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            MainActor.assumeIsolated {
                self.synchronizeRegistrations()
            }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        recoveryTimer = timer
    }

    private func synchronizeRegistrations() {
        guard eventHandler != nil else { return }
        let availableFolders = folderStore.refreshLocations()
        let configured = allConfiguredShortcuts(onlyEnabled: true)
        var desired: [DesiredRegistration] = []
        var states: [Target: RegistrationState] = [:]
        var needsRecovery = false

        for item in configured {
            if case .folder(let id) = item.target, !availableFolders.contains(id) {
                states[item.target] = .unavailable("找不到資料夾")
                needsRecovery = true
            } else {
                desired.append(item)
            }
        }

        let desiredByTarget = Dictionary(uniqueKeysWithValues: desired.map { ($0.target, $0.shortcut) })
        let registrationsToRemove = registrations.compactMap { target, registration in
            desiredByTarget[target] == registration.shortcut ? nil : target
        }
        for target in registrationsToRemove {
            guard let registration = registrations.removeValue(forKey: target) else { continue }
            UnregisterEventHotKey(registration.reference)
            identifiers.removeValue(forKey: registration.identifier)
        }

        var claimedShortcuts: [GlobalShortcut: DesiredRegistration] = [:]
        for item in desired {
            if let owner = claimedShortcuts[item.shortcut], owner.target != item.target {
                states[item.target] = .unavailable("已由「\(owner.displayName)」使用")
                // An app-to-app duplicate only changes when the rules do.
                // Either side of a folder duplicate can disappear on its own.
                if case .folder = owner.target { needsRecovery = true }
                if case .folder = item.target { needsRecovery = true }
                continue
            }
            claimedShortcuts[item.shortcut] = item

            if registrations[item.target]?.shortcut == item.shortcut {
                states[item.target] = .active
                continue
            }

            let identifier = nextIdentifier
            nextIdentifier &+= 1
            var reference: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: identifier)
            let status = RegisterEventHotKey(
                item.shortcut.keyCode,
                carbonModifiers(for: item.shortcut),
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &reference
            )

            if status == noErr, let reference {
                registrations[item.target] = Registration(
                    reference: reference,
                    identifier: identifier,
                    shortcut: item.shortcut
                )
                identifiers[identifier] = item.target
                states[item.target] = .active
            } else if status == eventHotKeyExistsErr {
                states[item.target] = .unavailable("已被 macOS 或其他 App 佔用")
                needsRecovery = true
            } else {
                states[item.target] = .unavailable("註冊失敗（\(status)）")
                needsRecovery = true
            }
        }

        let applications: [String: RegistrationState] = states.reduce(into: [:]) { result, item in
            if case .application(let identifier) = item.key {
                result[identifier] = item.value
            }
        }
        let folders: [UUID: RegistrationState] = states.reduce(into: [:]) { result, item in
            if case .folder(let id) = item.key {
                result[id] = item.value
            }
        }
        updateRecoveryTimer(needed: needsRecovery)
        publishRegistrationStates(applications: applications, folders: folders)
    }

    private func publishRegistrationStates(
        applications: [String: RegistrationState], folders: [UUID: RegistrationState]
    ) {
        if applicationRegistrationStates != applications { applicationRegistrationStates = applications }
        if folderRegistrationStates != folders { folderRegistrationStates = folders }
    }

    private func allConfiguredShortcuts(onlyEnabled: Bool = false) -> [DesiredRegistration] {
        let applications = store.rules.compactMap { rule -> DesiredRegistration? in
            guard (!onlyEnabled || rule.enabled), let shortcut = rule.shortcut else { return nil }
            return DesiredRegistration(
                target: .application(rule.applicationIdentifier),
                shortcut: shortcut,
                displayName: rule.applicationName
            )
        }
        let folders = folderStore.folders.compactMap { folder -> DesiredRegistration? in
            guard (!onlyEnabled || folder.enabled), let shortcut = folder.shortcut else { return nil }
            return DesiredRegistration(
                target: .folder(folder.id),
                shortcut: shortcut,
                displayName: folder.folderName
            )
        }
        return applications + folders
    }

    private func setAllEnabledShortcutsUnavailable(_ message: AppText) {
        let applications: [String: RegistrationState] = Dictionary(
            uniqueKeysWithValues: store.rules.compactMap { rule in
                guard rule.enabled, rule.shortcut != nil else { return nil }
                return (rule.applicationIdentifier, .unavailable(message))
            }
        )
        let folders: [UUID: RegistrationState] = Dictionary(
            uniqueKeysWithValues: folderStore.folders.compactMap { folder in
                guard folder.enabled, folder.shortcut != nil else { return nil }
                return (folder.id, .unavailable(message))
            }
        )
        publishRegistrationStates(applications: applications, folders: folders)
    }

    private func handle(identifier: UInt32) {
        guard let target = identifiers[identifier] else { return }
        switch target {
        case .application(let applicationIdentifier):
            onTriggerApplication?(applicationIdentifier)
        case .folder(let id):
            onTriggerFolder?(id)
        }
    }

    private func carbonModifiers(for shortcut: GlobalShortcut) -> UInt32 {
        shortcut.modifiers.reduce(into: UInt32(0)) { result, modifier in
            switch modifier {
            case .control: result |= UInt32(controlKey)
            case .option: result |= UInt32(optionKey)
            case .shift: result |= UInt32(shiftKey)
            case .command: result |= UInt32(cmdKey)
            }
        }
    }

    private static let eventHandlerCallback: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else { return OSStatus(eventNotHandledErr) }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr, hotKeyID.signature == signature else {
            return OSStatus(eventNotHandledErr)
        }

        let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
        MainActor.assumeIsolated {
            manager.handle(identifier: hotKeyID.id)
        }
        return noErr
    }
}
