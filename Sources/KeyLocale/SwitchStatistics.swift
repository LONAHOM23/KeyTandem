import Combine
import Foundation

final class SwitchStatistics: ObservableObject {
    private static let automaticSwitchCountKey = "AutomaticSwitchCount"
    private static let applicationOpenCountKey = "ShortcutApplicationOpenCount"
    private static let folderOpenCountKey = "ShortcutFolderOpenCount"
    private let defaults: UserDefaults

    @Published private(set) var automaticSwitchCount: Int
    @Published private(set) var applicationOpenCount: Int
    @Published private(set) var folderOpenCount: Int

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        automaticSwitchCount = defaults.integer(forKey: Self.automaticSwitchCountKey)
        applicationOpenCount = defaults.integer(forKey: Self.applicationOpenCountKey)
        folderOpenCount = defaults.integer(forKey: Self.folderOpenCountKey)
    }

    func recordAutomaticSwitch() {
        automaticSwitchCount += 1
        defaults.set(automaticSwitchCount, forKey: Self.automaticSwitchCountKey)
    }

    func recordApplicationOpen() {
        applicationOpenCount += 1
        defaults.set(applicationOpenCount, forKey: Self.applicationOpenCountKey)
    }

    func recordFolderOpen() {
        folderOpenCount += 1
        defaults.set(folderOpenCount, forKey: Self.folderOpenCountKey)
    }
}
