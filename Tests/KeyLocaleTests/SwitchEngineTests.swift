import AppKit
import XCTest
@testable import KeyLocale

@MainActor
final class SwitchEngineTests: XCTestCase {
    func testRapidActivationsAndDuplicateNotificationPreserveManualChoice() throws {
        let fixture = try Fixture()
        defer { fixture.stop() }
        fixture.engine.start()
        fixture.waitUntil { fixture.sources.current == "a" }

        fixture.activate(fixture.dock)
        fixture.activate(fixture.finder)
        fixture.activate(fixture.dock)
        fixture.waitUntil { fixture.sources.current == "b" }
        XCTAssertEqual(fixture.sources.requests, ["a", "b"])

        fixture.sources.current = "manual"
        fixture.activate(fixture.dock)
        fixture.pump(for: 0.85)
        XCTAssertEqual(fixture.sources.current, "manual")
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 2)
    }

    func testRetriesAnEarlyActivationAndVerifiesEvenWhenAPIReportsSuccess() throws {
        let fixture = try Fixture()
        defer { fixture.stop() }
        fixture.frontmost = nil
        fixture.sources.unverifiedSelections = 1
        fixture.engine.start()
        fixture.announce(fixture.dock)
        fixture.pump(for: 0.03)
        XCTAssertTrue(fixture.sources.requests.isEmpty)

        fixture.frontmost = fixture.dock
        fixture.waitUntil { fixture.sources.current == "b" }
        XCTAssertEqual(fixture.sources.requests, ["b", "b"])
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 1)
    }

    func testMissingActivationIsRecoveredByWatchdogAndWakeDoesNotOverrideManualChoice() throws {
        let fixture = try Fixture()
        defer { fixture.stop() }
        fixture.engine.start()
        fixture.waitUntil { fixture.sources.current == "a" }
        fixture.frontmost = fixture.dock
        fixture.waitUntil(timeout: 1) { fixture.sources.current == "b" }

        fixture.sources.current = "manual"
        fixture.center.post(name: NSWorkspace.didWakeNotification, object: nil)
        fixture.pump(for: 0.8)
        XCTAssertEqual(fixture.sources.current, "manual")

        fixture.frontmost = fixture.finder
        fixture.center.post(name: NSWorkspace.didWakeNotification, object: nil)
        fixture.waitUntil { fixture.sources.current == "a" }
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 3)
    }

    func testReturnFromKeyLocaleCountsAsNewActivation() throws {
        let fixture = try Fixture(ownBundleIdentifier: "com.apple.dock")
        defer { fixture.stop() }
        fixture.engine.start()
        fixture.waitUntil { fixture.sources.current == "a" }
        fixture.sources.current = "manual"
        fixture.activate(fixture.dock)
        XCTAssertEqual(fixture.engine.lastExternalApplication, fixture.finder)
        fixture.activate(fixture.finder)
        fixture.waitUntil { fixture.sources.current == "a" }
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 2)
    }

    func testStopCancelsPendingRetryAndAllowsCleanRestart() throws {
        let fixture = try Fixture()
        defer { fixture.stop() }
        fixture.sources.failedSelections = 1
        fixture.engine.start()
        fixture.waitUntil { fixture.sources.requests.count == 1 }
        fixture.engine.stop()
        fixture.pump(for: 0.6)
        XCTAssertEqual(fixture.sources.requests, ["a"])
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 0)

        fixture.engine.start()
        fixture.engine.start()
        fixture.waitUntil { fixture.sources.current == "a" }
        XCTAssertEqual(fixture.sources.requests, ["a", "a"])
    }

    func testPermanentFailureStopsAfterSixAttemptsAndDoesNotCount() throws {
        let fixture = try Fixture()
        defer { fixture.stop() }
        fixture.sources.failedSelections = 10
        fixture.engine.start()
        fixture.waitUntil(timeout: 4) { fixture.engine.status.isError }
        XCTAssertEqual(fixture.sources.requests, Array(repeating: "a", count: 6))
        XCTAssertEqual(fixture.statistics.automaticSwitchCount, 0)
        XCTAssertEqual(fixture.sources.current, "manual")
    }

    private final class Sources: SwitchInputSources {
        var current = "manual"
        var failedSelections = 0
        var unverifiedSelections = 0
        var requests: [String] = []

        func currentSourceID() -> String? { current }
        func enabledSources() -> [InputSourceDescriptor] { [] }
        func selectStatus(sourceID: String) -> Int32 {
            requests.append(sourceID)
            if failedSelections > 0 {
                failedSelections -= 1
                return -1
            }
            if unverifiedSelections > 0 {
                unverifiedSelections -= 1
            } else {
                current = sourceID
            }
            return 0
        }
    }

    @MainActor
    private final class Fixture {
        let finder: NSRunningApplication
        let dock: NSRunningApplication
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = "KeyLocaleSwitchEngineTests." + UUID().uuidString
        let defaults: UserDefaults
        let center = NotificationCenter()
        let statistics: SwitchStatistics
        let store: RuleStore
        let sources = Sources()
        var frontmost: NSRunningApplication?
        private(set) lazy var engine = SwitchEngine(
            store: store, inputSources: sources, statistics: statistics, ownBundleIdentifier: ownBundleIdentifier,
            frontmostApplication: { [weak self] in self?.frontmost }, workspaceCenter: center
        )
        let ownBundleIdentifier: String

        init(ownBundleIdentifier: String = "com.example.KeyLocaleTest") throws {
            guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first,
                  let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
                throw XCTSkip("This test needs a macOS GUI session for app identities; it does not activate any apps.")
            }
            self.finder = finder
            self.dock = dock
            self.frontmost = finder
            self.ownBundleIdentifier = ownBundleIdentifier
            self.defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            self.statistics = SwitchStatistics(defaults: defaults)
            self.store = RuleStore(configurationURL: directory.appendingPathComponent("rules.json"))
            store.upsert(AppRule(applicationIdentifier: "com.apple.finder", applicationName: "A", inputSourceID: "a", enabled: true))
            store.upsert(AppRule(applicationIdentifier: "com.apple.dock", applicationName: "B", inputSourceID: "b", enabled: true))
        }

        func activate(_ app: NSRunningApplication) {
            frontmost = app
            announce(app)
        }

        func announce(_ app: NSRunningApplication) {
            center.post(name: NSWorkspace.didActivateApplicationNotification, object: nil,
                        userInfo: [NSWorkspace.applicationUserInfoKey: app])
        }

        func pump(for seconds: TimeInterval) {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
        }

        func waitUntil(timeout: TimeInterval = 0.75, _ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
            let deadline = ProcessInfo.processInfo.systemUptime + timeout
            while !condition() && ProcessInfo.processInfo.systemUptime < deadline {
                _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.005))
            }
            XCTAssertTrue(condition(), "Timed out waiting for switch", file: file, line: line)
        }

        func stop() {
            engine.stop()
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
    }
}
