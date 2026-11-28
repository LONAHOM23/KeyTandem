import XCTest
@testable import KeyLocale

final class InputSourceManagerTests: XCTestCase {
    func testEnabledSourcesContainOnlyKeyboardInputSources() throws {
        let inputSources = InputSourceManager()
        guard inputSources.currentSourceID() != nil else {
            throw XCTSkip("This test needs a macOS session with a current keyboard input source.")
        }
        let identifiers = Set(inputSources.enabledSources().map(\.id))

        XCTAssertFalse(identifiers.isEmpty)
        XCTAssertFalse(identifiers.contains("com.apple.CharacterPaletteIM"))
        XCTAssertFalse(identifiers.contains("com.apple.PressAndHold"))
    }
}
