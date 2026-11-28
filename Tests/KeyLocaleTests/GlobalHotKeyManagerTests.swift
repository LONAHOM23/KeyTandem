import AppKit
import Carbon.HIToolbox
import Combine
import XCTest
@testable import KeyLocale

@MainActor
final class GlobalHotKeyManagerTests: XCTestCase {
    func testRegistersAndUnregistersAvailableShortcut() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let store = RuleStore(
            configurationURL: temporaryDirectory.appendingPathComponent("rules.json")
        )
        store.upsert(AppRule(
            applicationIdentifier: "com.example.HotKeyTarget",
            applicationName: "HotKey Target",
            inputSourceID: "source.english",
            enabled: true,
            shortcut: uncommonShortcut
        ))
        let folderStore = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )
        let manager = GlobalHotKeyManager(store: store, folderStore: folderStore)

        manager.start()
        XCTAssertEqual(manager.applicationRegistrationStates["com.example.HotKeyTarget"], .active)

        manager.stop()
        XCTAssertTrue(manager.applicationRegistrationStates.isEmpty)
    }

    func testDuplicateShortcutIsReportedWithoutReplacingFirstRegistration() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let store = RuleStore(
            configurationURL: temporaryDirectory.appendingPathComponent("rules.json")
        )
        store.upsert(AppRule(
            applicationIdentifier: "com.example.First",
            applicationName: "First",
            inputSourceID: "source.english",
            enabled: true,
            shortcut: uncommonShortcut
        ))
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Second",
            applicationName: "Second",
            inputSourceID: "source.chinese",
            enabled: true,
            shortcut: uncommonShortcut
        ))
        let folderStore = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )
        let manager = GlobalHotKeyManager(store: store, folderStore: folderStore)
        defer { manager.stop() }

        manager.start()

        XCTAssertEqual(manager.applicationRegistrationStates["com.example.First"], .active)
        XCTAssertEqual(
            manager.applicationRegistrationStates["com.example.Second"],
            .unavailable("已由「\("First")」使用")
        )
    }

    func testFolderShortcutConflictsWithApplicationShortcut() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let folderURL = temporaryDirectory.appendingPathComponent("Projects", isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let store = RuleStore(
            configurationURL: temporaryDirectory.appendingPathComponent("rules.json")
        )
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Editor",
            applicationName: "Editor",
            inputSourceID: "source.english",
            enabled: true,
            shortcut: uncommonShortcut
        ))
        let folderStore = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )
        XCTAssertTrue(try folderStore.addFolder(at: folderURL))
        let folder = try XCTUnwrap(folderStore.folders.first)
        let manager = GlobalHotKeyManager(store: store, folderStore: folderStore)
        defer { manager.stop() }
        manager.start()

        XCTAssertEqual(
            manager.availability(of: uncommonShortcut, excludingFolder: folder.id),
            .unavailable("已由「\("Editor")」使用")
        )
    }

    private var uncommonShortcut: GlobalShortcut {
        GlobalShortcut(
            keyCode: 25,
            key: "9",
            modifiers: [.control, .option, .shift, .command]
        )
    }

    func testMissingFolderShortcutRecoversAutomatically() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let folder = directory.appendingPathComponent("Recovered", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let folderStore = FolderShortcutStore(configurationURL: directory.appendingPathComponent("folders.json"))
        try folderStore.addFolder(at: folder)
        let id = folderStore.folders[0].id
        folderStore.setShortcut(uncommonShortcut, for: id)
        try FileManager.default.removeItem(at: folder)
        let manager = GlobalHotKeyManager(
            store: RuleStore(configurationURL: directory.appendingPathComponent("rules.json")),
            folderStore: folderStore
        )
        manager.start()
        defer { manager.stop() }
        XCTAssertEqual(manager.folderRegistrationStates[id], .unavailable("找不到資料夾"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let deadline = Date().addingTimeInterval(8)
        while manager.folderRegistrationStates[id] != .active && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(manager.folderRegistrationStates[id], .active)
    }

    func testCarbonConflictRecoversAfterShortcutIsReleasedWithoutWorkspaceEvent() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = RuleStore(configurationURL: directory.appendingPathComponent("rules.json"))
        let identifier = "com.example.Blocked"
        store.upsert(AppRule(applicationIdentifier: identifier, applicationName: "Blocked",
                             inputSourceID: "source.english", enabled: true, shortcut: uncommonShortcut))
        let center = NotificationCenter()
        let manager = GlobalHotKeyManager(
            store: store,
            folderStore: FolderShortcutStore(configurationURL: directory.appendingPathComponent("folders.json")),
            workspaceCenter: center
        )
        let modifiers = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        var blockingKey: EventHotKeyRef?
        XCTAssertEqual(RegisterEventHotKey(
            uncommonShortcut.keyCode, modifiers, EventHotKeyID(signature: 0x4B4C5453, id: 1),
            GetApplicationEventTarget(), 0, &blockingKey
        ), noErr)
        defer { if let blockingKey { UnregisterEventHotKey(blockingKey) } }
        defer { manager.stop() }

        manager.start()
        guard case .unavailable = manager.applicationRegistrationStates[identifier] else {
            return XCTFail("Expected the test registration to block the shortcut")
        }
        var publications = 0
        let observation = manager.$applicationRegistrationStates.dropFirst().sink { _ in publications += 1 }
        defer { observation.cancel() }
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertEqual(publications, 0)

        XCTAssertEqual(UnregisterEventHotKey(try XCTUnwrap(blockingKey)), noErr)
        blockingKey = nil
        let deadline = Date(timeIntervalSinceNow: 8)
        while manager.applicationRegistrationStates[identifier] != .active && Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        XCTAssertEqual(manager.applicationRegistrationStates[identifier], .active)
        XCTAssertEqual(publications, 1)
    }

    func testWakeImmediatelyRecoversMissingFolderAndStopRemovesObservers() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let folder = directory.appendingPathComponent("Recovered", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = FolderShortcutStore(configurationURL: directory.appendingPathComponent("folders.json"))
        try store.addFolder(at: folder)
        let id = try XCTUnwrap(store.folders.first?.id)
        store.setShortcut(uncommonShortcut, for: id)
        try FileManager.default.removeItem(at: folder)
        let center = NotificationCenter()
        let manager = GlobalHotKeyManager(
            store: RuleStore(configurationURL: directory.appendingPathComponent("rules.json")),
            folderStore: store, workspaceCenter: center
        )
        manager.start()
        defer { manager.stop() }
        XCTAssertEqual(manager.folderRegistrationStates[id], .unavailable("找不到資料夾"))

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertEqual(manager.folderRegistrationStates[id], .active)

        manager.stop()
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        store.setShortcut(uncommonShortcut, for: id)
        XCTAssertTrue(manager.folderRegistrationStates.isEmpty)
    }

    func testDuplicateFolderRecoversWhenOwningFolderDisappears() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FolderShortcutStore(configurationURL: directory.appendingPathComponent("folders.json"))
        let first = directory.appendingPathComponent("First", isDirectory: true)
        for url in [first, directory.appendingPathComponent("Second", isDirectory: true)] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try store.addFolder(at: url)
            store.setShortcut(uncommonShortcut, for: try XCTUnwrap(store.folders.last?.id))
        }
        let firstID = store.folders[0].id
        let secondID = store.folders[1].id
        let manager = GlobalHotKeyManager(
            store: RuleStore(configurationURL: directory.appendingPathComponent("rules.json")),
            folderStore: store
        )
        manager.start()
        defer { manager.stop() }
        XCTAssertEqual(manager.folderRegistrationStates[firstID], .active)
        XCTAssertEqual(manager.folderRegistrationStates[secondID], .unavailable("已由「\("First")」使用"))

        try FileManager.default.removeItem(at: first)
        let deadline = Date(timeIntervalSinceNow: 8)
        while manager.folderRegistrationStates[secondID] != .active && Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        XCTAssertEqual(manager.folderRegistrationStates[firstID], .unavailable("找不到資料夾"))
        XCTAssertEqual(manager.folderRegistrationStates[secondID], .active)
    }

    private func makeTemporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }
}
