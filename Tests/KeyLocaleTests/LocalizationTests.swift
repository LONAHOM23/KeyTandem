import XCTest
@testable import KeyLocale

@MainActor
final class LocalizationTests: XCTestCase {
    func testPreferencePersistsWithoutChangingOtherSettings() throws {
        let suite = "KeyLocaleLanguageTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(123, forKey: "AutomaticSwitchCount")
        let settings = LanguageSettings(defaults: defaults)
        XCTAssertEqual(settings.language, .traditional)
        settings.language = .simplified
        XCTAssertEqual(LanguageSettings(defaults: defaults).language, .simplified)
        settings.language = .english
        XCTAssertEqual(defaults.string(forKey: LanguageSettings.preferenceKey), "en")
        XCTAssertEqual(LanguageSettings(defaults: defaults).language, .english)
        settings.language = .traditional
        XCTAssertEqual(LanguageSettings(defaults: defaults).language, .traditional)
        XCTAssertEqual(defaults.integer(forKey: "AutomaticSwitchCount"), 123)
    }

    func testLanguageChangeNotifiesOnceAndDoesNotNotifyRuleChanges() throws {
        let suite = "KeyLocaleLanguageTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = LanguageSettings(defaults: defaults)
        let change = expectation(description: "Language changed")
        change.assertForOverFulfill = true
        let rules = expectation(description: "No rule changes")
        rules.isInverted = true
        let folders = expectation(description: "No folder changes")
        folders.isInverted = true
        let center = NotificationCenter.default
        let observers = [
            center.addObserver(forName: .keyLocaleLanguageDidChange, object: settings, queue: .main) { _ in change.fulfill() },
            center.addObserver(forName: .keyLocaleRulesDidChange, object: nil, queue: .main) { _ in rules.fulfill() },
            center.addObserver(forName: .keyLocaleFolderShortcutsDidChange, object: nil, queue: .main) { _ in folders.fulfill() }
        ]
        defer { observers.forEach(center.removeObserver) }
        settings.language = .english
        settings.language = .english
        wait(for: [change, rules, folders], timeout: 0.1)
    }

    func testInvalidSavedLanguageKeepsTraditionalDefault() throws {
        let suite = "KeyLocaleLanguageTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("unknown", forKey: LanguageSettings.preferenceKey)
        XCTAssertEqual(LanguageSettings(defaults: defaults).language, .traditional)
    }

    func testCoreLabelsInAllLanguages() {
        XCTAssertEqual(AppLanguage.allCases.map(\.title), ["繁體中文", "简体中文", "English"])
        let labels: [(AppText, String, String, String)] = [
            ("App 規則", "App 規則", "App 规则", "App Rules"),
            ("資料夾快捷鍵", "資料夾快捷鍵", "文件夹快捷键", "Folder Shortcuts"),
            ("管理規則…", "管理規則…", "管理规则…", "Manage Rules…"),
            ("設定快捷鍵", "設定快捷鍵", "设置快捷键", "Set Shortcut"),
            ("登入時自動啟動", "登入時自動啟動", "登录时自动启动", "Launch at Login"),
            ("結束 KeyTandem", "結束 KeyTandem", "退出 KeyTandem", "Quit KeyTandem"),
            ("開發者", "開發者", "开发者", "Developer"),
            ("\(3) 次", "3 次", "3 次", "3")
        ]
        for (message, traditional, simplified, english) in labels {
            XCTAssertEqual(message.rendered(in: .traditional), traditional)
            XCTAssertEqual(message.rendered(in: .simplified), simplified)
            XCTAssertEqual(message.rendered(in: .english), english)
        }
    }

    func testDeveloperProfileMatchesInterfaceLanguage() {
        XCTAssertEqual(AppLanguage.traditional.developerProfileURL.absoluteString, "https://www.youtube.com/@LonaHom")
        XCTAssertEqual(AppLanguage.simplified.developerProfileURL.absoluteString, "https://xhslink.cn/o/7ncB6esZNYj")
        XCTAssertEqual(AppLanguage.english.developerProfileURL.absoluteString, "https://www.instagram.com/lonahom/")
    }

    func testDynamicNamesPathsAndPercentCharactersStayUnchanged() {
        let name = "資料夾 %@ 100% 🐱"
        let message: AppText = "指定「\(name)」的輸入法"
        XCTAssertEqual(message.rendered(in: .simplified), "指定「\(name)」的输入法")
        XCTAssertEqual(message.rendered(in: .english), "Set Input Source for “\(name)”")
        let path = "/測試/資料夾/繁體.txt"
        let detail = "Error %@：原始訊息"
        let error: AppText = "無法讀取 App 規則，原檔案已保留。修復檔案後請重新讀取。\n\(path)\n\(detail)"
        XCTAssertEqual(error.rendered(in: .simplified), "无法读取 App 规则，原文件已保留。修复文件后请重新读取。\n\(path)\n\(detail)")
        XCTAssertEqual(error.rendered(in: .english),
                       "Couldn't read app rules. The original file was kept. Repair it, then click Reload.\n\(path)\n\(detail)")
        let percent: AppText = "100% \(name)"
        XCTAssertEqual(percent.rendered(in: .simplified), "100% \(name)")
        XCTAssertEqual(percent.rendered(in: .english), "100% \(name)")
        let assignSource: AppText = "將「\(name)」設為「\("ABC")」"
        XCTAssertEqual(assignSource.rendered(in: .english), "Set “\(name)” to use “ABC”")
    }

    func testStoredMessagesAndNestedErrorsCanBeRenderedAgain() {
        let name = "測試檔案"
        let error = FolderShortcutStore.StoreError.notFolder.message
        let message: AppText = "\(name)：\(error)"
        XCTAssertEqual(message.rendered(in: .traditional), "測試檔案：只能加入資料夾")
        XCTAssertEqual(message.rendered(in: .simplified), "測試檔案：只能添加文件夹")
        XCTAssertEqual(message.rendered(in: .english), "測試檔案：Only folders can be added")
        XCTAssertEqual(message.rendered(in: .traditional), "測試檔案：只能加入資料夾")
        let count: AppText = "已加入 \(2) 個，略過 \(3) 個重複資料夾"
        XCTAssertEqual(count.rendered(in: .simplified), "已添加 2 个，跳过 3 个重复文件夹")
    }

    func testAllTranslationsHaveMatchingPlaceholders() {
        XCTAssertEqual(Set(L10n.english.keys), Set(L10n.simplified.keys))
        for catalog in [L10n.simplified, L10n.english] {
            for (original, translated) in catalog {
                XCTAssertFalse(translated.isEmpty, original)
                XCTAssertEqual(original.components(separatedBy: "%@").count,
                               translated.components(separatedBy: "%@").count, original)
            }
        }
    }

    func testEnglishCatalogDoesNotFallBackToChinese() {
        for (original, translated) in L10n.english {
            XCTAssertNil(translated.range(of: "\\p{Han}", options: .regularExpression), original)
        }
    }

    func testRedesignedSettingsLabelsAndMessages() {
        let labels: [(AppText, String)] = [
            ("搜尋 App", "搜索 App"),
            ("搜尋資料夾或路徑", "搜索文件夹或路径"),
            ("自動輸入法", "自动输入法"),
            ("開啟快捷鍵", "打开快捷键"),
            ("清除快捷鍵", "清除快捷键"),
            ("累計使用", "累计使用"),
            ("資料夾開啟", "文件夹打开"),
            ("移除資料夾快捷鍵？", "移除文件夹快捷键？")
        ]
        for (message, expected) in labels {
            XCTAssertEqual(message.rendered(in: .simplified), expected)
            XCTAssertEqual(message.rendered(in: .traditional), message.key)
        }
        let name = "繁體資料夾"
        let confirmation: AppText = "只會移除「\(name)」的快捷設定，不會刪除資料夾或檔案。"
        XCTAssertEqual(confirmation.rendered(in: .simplified),
                       "只会移除「繁體資料夾」的快捷设置，不会删除文件夹或文件。")
        let result: AppText = "\(2) / \(10) 個 App"
        XCTAssertEqual(result.rendered(in: .simplified), "2 / 10 个 App")
    }
}
