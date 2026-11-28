import XCTest
@testable import KeyLocale

final class SwitchStatisticsTests: XCTestCase {
    func testCountsPersistIndependently() {
        let suiteName = "SwitchStatisticsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let statistics = SwitchStatistics(defaults: defaults)
        XCTAssertEqual(statistics.automaticSwitchCount, 0)
        XCTAssertEqual(statistics.applicationOpenCount, 0)
        XCTAssertEqual(statistics.folderOpenCount, 0)

        statistics.recordAutomaticSwitch()
        statistics.recordAutomaticSwitch()
        statistics.recordApplicationOpen()
        statistics.recordFolderOpen()
        statistics.recordFolderOpen()
        statistics.recordFolderOpen()

        let reloadedStatistics = SwitchStatistics(defaults: defaults)
        XCTAssertEqual(reloadedStatistics.automaticSwitchCount, 2)
        XCTAssertEqual(reloadedStatistics.applicationOpenCount, 1)
        XCTAssertEqual(reloadedStatistics.folderOpenCount, 3)
    }
}
