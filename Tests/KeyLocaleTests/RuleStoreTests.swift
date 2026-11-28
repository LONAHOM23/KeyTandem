import XCTest
@testable import KeyLocale

@MainActor
final class RuleStoreTests: XCTestCase {
    func testFreshStoreStartsWithNoRules() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let configurationURL = temporaryDirectory.appendingPathComponent("rules.json")

        let store = RuleStore(configurationURL: configurationURL)

        XCTAssertTrue(store.rules.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: configurationURL.path))
    }

    func testUpsertPersistsAndReplacesRuleByBundleIdentifier() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let configurationURL = temporaryDirectory.appendingPathComponent("rules.json")
        let store = RuleStore(configurationURL: configurationURL)
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Editor",
            applicationName: "Editor",
            inputSourceID: "source.english",
            enabled: true
        ))
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Editor",
            applicationName: "Editor",
            inputSourceID: "source.chinese",
            enabled: false
        ))

        XCTAssertEqual(store.rules.count, 1)
        XCTAssertEqual(store.rules.first?.inputSourceID, "source.chinese")
        XCTAssertEqual(store.rules.first?.enabled, false)

        let reloaded = RuleStore(configurationURL: configurationURL)
        XCTAssertEqual(reloaded.rules, store.rules)
    }

    func testRemovePersists() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let configurationURL = temporaryDirectory.appendingPathComponent("rules.json")
        let store = RuleStore(configurationURL: configurationURL)
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Terminal",
            applicationName: "Terminal",
            inputSourceID: "source.english",
            enabled: true
        ))
        store.remove(applicationIdentifier: "com.example.Terminal")

        let reloaded = RuleStore(configurationURL: configurationURL)
        XCTAssertTrue(reloaded.rules.isEmpty)
    }

    func testShortcutPersistsAndCanBeCleared() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let configurationURL = temporaryDirectory.appendingPathComponent("rules.json")
        let store = RuleStore(configurationURL: configurationURL)
        store.upsert(AppRule(
            applicationIdentifier: "com.example.Chat",
            applicationName: "Chat",
            inputSourceID: "source.chinese",
            enabled: true
        ))
        let shortcut = GlobalShortcut(
            keyCode: 13,
            key: "W",
            modifiers: [.control, .option]
        )

        store.setShortcut(shortcut, for: "com.example.Chat")
        XCTAssertEqual(RuleStore(configurationURL: configurationURL).rules.first?.shortcut, shortcut)

        store.setShortcut(nil, for: "com.example.Chat")
        XCTAssertNil(RuleStore(configurationURL: configurationURL).rules.first?.shortcut)
    }

    func testLoadsRuleCreatedBeforeShortcutsWereAdded() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let configurationURL = temporaryDirectory.appendingPathComponent("rules.json")
        try FileManager.default.createDirectory(
            at: temporaryDirectory,
            withIntermediateDirectories: true
        )
        let legacyJSON = """
        [{
          "applicationIdentifier": "com.example.Legacy",
          "applicationName": "Legacy",
          "inputSourceID": "source.english",
          "enabled": true
        }]
        """
        try Data(legacyJSON.utf8).write(to: configurationURL)

        let store = RuleStore(configurationURL: configurationURL)

        XCTAssertEqual(store.rules.count, 1)
        XCTAssertNil(store.rules.first?.shortcut)
    }

    func testShortcutDisplayNameUsesMacModifierOrder() {
        let shortcut = GlobalShortcut(
            keyCode: 13,
            key: "W",
            modifiers: [.command, .control, .option, .shift]
        )

        XCTAssertEqual(shortcut.displayName, "⌃⌥⇧⌘W")
    }

    private func makeTemporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func testRememberingInputSourcePreservesShortcutAcrossReload() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("rules.json")
        let store = RuleStore(configurationURL: url)
        let shortcut = GlobalShortcut(keyCode: 13, key: "W", modifiers: [.option])
        store.upsert(AppRule(applicationIdentifier: "test.chat", applicationName: "Chat", inputSourceID: "abc", enabled: false, shortcut: shortcut))
        store.rememberInputSource("rime", for: "test.chat", applicationName: "Chat Updated")
        let rule = try XCTUnwrap(RuleStore(configurationURL: url).rule(for: "test.chat"))
        XCTAssertEqual(rule.shortcut, shortcut)
        XCTAssertEqual(rule.inputSourceID, "rime")
        XCTAssertEqual(rule.applicationName, "Chat Updated")
        XCTAssertTrue(rule.enabled)
        store.setShortcut(nil, for: "test.chat")
        XCTAssertNil(RuleStore(configurationURL: url).rule(for: "test.chat")?.shortcut)
    }

    func testCorruptFileIsPreservedUntilSuccessfulReload() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("rules.json")
        let damaged = Data("[{broken".utf8)
        try damaged.write(to: url)
        let store = RuleStore(configurationURL: url)
        XCTAssertNotNil(store.errorMessage)
        store.rememberInputSource("abc", for: "test.app", applicationName: "Test")
        XCTAssertTrue(store.rules.isEmpty)
        XCTAssertEqual(try Data(contentsOf: url), damaged)
        try Data("[]".utf8).write(to: url)
        store.reload()
        XCTAssertNil(store.errorMessage)
        store.rememberInputSource("abc", for: "test.app", applicationName: "Test")
        XCTAssertEqual(RuleStore(configurationURL: url).rules.count, 1)
    }

    func testFailedWriteDoesNotApplyChangeAndCanBeRetried() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("rules.json")
        let store = RuleStore(configurationURL: url)
        store.rememberInputSource("abc", for: "test.app", applicationName: "Test")
        let previous = store.rules
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        store.setInputSource("rime", for: "test.app")
        XCTAssertEqual(store.rules, previous)
        XCTAssertNotNil(store.errorMessage)
        try FileManager.default.removeItem(at: url)
        store.setInputSource("rime", for: "test.app")
        XCTAssertNil(store.errorMessage)
        XCTAssertEqual(RuleStore(configurationURL: url).rules.first?.inputSourceID, "rime")
    }
}
