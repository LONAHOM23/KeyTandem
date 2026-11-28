import ServiceManagement
import XCTest
@testable import KeyLocale

@MainActor
final class LoginItemManagerTests: XCTestCase {
    func testPendingApprovalIsRegisteredAndDoesNotRegisterAgain() {
        var registrations = 0
        var removals = 0
        let manager = LoginItemManager(
            readStatus: { .requiresApproval },
            register: { registrations += 1 },
            unregister: { removals += 1 }
        )
        XCTAssertFalse(manager.isEnabled)
        XCTAssertTrue(manager.isRegistered)
        XCTAssertTrue(manager.setEnabled(true))
        XCTAssertEqual(registrations, 0)
        XCTAssertTrue(manager.setEnabled(false))
        XCTAssertEqual(removals, 1)
    }

    func testRegistrationFailureIsVisibleAndRetryClearsError() {
        var shouldFail = true
        let manager = LoginItemManager(
            readStatus: { .notRegistered },
            register: { if shouldFail { throw CocoaError(.fileWriteNoPermission) } },
            unregister: {}
        )
        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertNotNil(manager.errorMessage)
        shouldFail = false
        XCTAssertTrue(manager.setEnabled(true))
        XCTAssertNil(manager.errorMessage)
    }
}
