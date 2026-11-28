import XCTest
@testable import KeyLocale

final class SettingsSearchTests: XCTestCase {
    func testEmptyAndWhitespaceOnlyQueriesMatchAllValues() {
        for query in ["", " ", "\t\n  ", "\u{3000}"] {
            XCTAssertTrue(SettingsSearch.matches(query, values: ["Downloads"]), query)
            XCTAssertTrue(SettingsSearch.matches(query, values: []), query)
        }
    }

    func testMatchingIgnoresLetterCase() {
        XCTAssertTrue(SettingsSearch.matches("wechat", values: ["WeChat", "com.tencent.xinWeChat"]))
        XCTAssertTrue(SettingsSearch.matches("DOWNLOADS", values: ["Downloads"]))
    }

    func testWhitespaceSeparatesTermsAcrossNameAndPath() {
        let values = ["Music Projects", "/Users/example/Downloads/2026"]
        XCTAssertTrue(SettingsSearch.matches("  music\tDOWNLOADS\n2026  ", values: values))
        XCTAssertTrue(SettingsSearch.matches("Projects\u{3000}Users", values: values))
    }

    func testEveryTermMustMatchAtLeastOneValue() {
        let values = ["Music Projects", "/Users/example/Downloads/2026"]
        XCTAssertFalse(SettingsSearch.matches("music missing", values: values))
        XCTAssertFalse(SettingsSearch.matches("Documents", values: values))
        XCTAssertFalse(SettingsSearch.matches("Music", values: []))
    }

    func testChineseNamesAndPathsMatchWithoutChangingTheirContent() {
        XCTAssertTrue(SettingsSearch.matches("音樂 專案", values: ["音樂", "/Users/example/專案/新歌"]))
        XCTAssertTrue(SettingsSearch.matches("音乐 项目", values: ["音乐", "/Users/example/项目/新歌"]))
        XCTAssertTrue(SettingsSearch.matches("新歌", values: ["音樂", "/Users/example/專案/新歌"]))
        XCTAssertFalse(SettingsSearch.matches("照片", values: ["音樂", "/Users/example/專案/新歌"]))
    }
}
