import XCTest
@testable import KeyLocale

final class SwitchAttemptGateTests: XCTestCase {
    func testCompletedSwitchBlocksQueuedRetries() {
        var gate = SwitchAttemptGate()
        let generation = gate.begin()

        XCTAssertTrue(gate.allows(generation))
        gate.complete(generation)
        XCTAssertFalse(gate.allows(generation))
    }

    func testNewAppTransitionInvalidatesOldRetries() {
        var gate = SwitchAttemptGate()
        let previousGeneration = gate.begin()
        let currentGeneration = gate.begin()

        XCTAssertFalse(gate.allows(previousGeneration))
        XCTAssertTrue(gate.allows(currentGeneration))
    }
}
