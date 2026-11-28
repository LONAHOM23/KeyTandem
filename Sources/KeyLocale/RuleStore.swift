import Combine
import Foundation

@MainActor
final class RuleStore: ObservableObject {
    @Published private(set) var rules: [AppRule] = []
    @Published private(set) var errorMessage: AppText?

    private let configurationURL: URL
    private var loadFailed = false

    init(configurationURL: URL? = nil) {
        self.configurationURL = configurationURL ?? Self.defaultConfigurationURL()
        load()
    }

    func rule(for applicationIdentifier: String) -> AppRule? {
        rules.first { $0.applicationIdentifier == applicationIdentifier }
    }

    func upsert(_ rule: AppRule) {
        var updated = rules
        if let index = updated.firstIndex(where: { $0.applicationIdentifier == rule.applicationIdentifier }) {
            updated[index] = rule
        } else {
            updated.append(rule)
        }
        commit(updated)
    }

    func rememberInputSource(_ inputSourceID: String, for identifier: String, applicationName: String) {
        var rule = rule(for: identifier) ?? AppRule(
            applicationIdentifier: identifier,
            applicationName: applicationName,
            inputSourceID: inputSourceID,
            enabled: true
        )
        rule.applicationName = applicationName
        rule.inputSourceID = inputSourceID
        rule.enabled = true
        upsert(rule)
    }

    func setEnabled(_ enabled: Bool, for applicationIdentifier: String) {
        guard let index = rules.firstIndex(where: { $0.applicationIdentifier == applicationIdentifier }) else { return }
        var updated = rules
        updated[index].enabled = enabled
        commit(updated)
    }

    func setInputSource(_ inputSourceID: String, for applicationIdentifier: String) {
        guard let index = rules.firstIndex(where: { $0.applicationIdentifier == applicationIdentifier }) else { return }
        var updated = rules
        updated[index].inputSourceID = inputSourceID
        commit(updated)
    }

    func setShortcut(_ shortcut: GlobalShortcut?, for applicationIdentifier: String) {
        guard let index = rules.firstIndex(where: { $0.applicationIdentifier == applicationIdentifier }) else { return }
        var updated = rules
        updated[index].shortcut = shortcut
        commit(updated)
    }

    func remove(applicationIdentifier: String) {
        commit(rules.filter { $0.applicationIdentifier != applicationIdentifier })
    }

    func reload() {
        load()
        if !loadFailed {
            NotificationCenter.default.post(name: .keyLocaleRulesDidChange, object: self)
        }
    }

    private func load() {
        do {
            let data = try Data(contentsOf: configurationURL)
            rules = normalized(try JSONDecoder().decode([AppRule].self, from: data))
            loadFailed = false
            errorMessage = nil
        } catch CocoaError.fileReadNoSuchFile {
            rules = []
            loadFailed = false
            errorMessage = nil
        } catch {
            loadFailed = true
            errorMessage = "無法讀取 App 規則，原檔案已保留。修復檔案後請重新讀取。\n\(configurationURL.path)\n\(error.localizedDescription)"
        }
    }

    private func normalized(_ proposed: [AppRule]) -> [AppRule] {
        var seen = Set<String>()
        return proposed.filter { rule in
            !rule.applicationIdentifier.isEmpty
                && !rule.inputSourceID.isEmpty
                && seen.insert(rule.applicationIdentifier).inserted
        }
        .sorted {
            $0.applicationName.localizedCaseInsensitiveCompare($1.applicationName) == .orderedAscending
        }
    }

    private func commit(_ proposed: [AppRule]) {
        guard !loadFailed else { return }
        let updated = normalized(proposed)
        do {
            try FileManager.default.createDirectory(
                at: configurationURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let data = try encoder.encode(updated)
            try data.write(to: configurationURL, options: .atomic)
            rules = updated
            errorMessage = nil
            NotificationCenter.default.post(name: .keyLocaleRulesDidChange, object: self)
        } catch {
            errorMessage = "App 規則未儲存，本次變更未套用。\n\(error.localizedDescription)"
            NSLog("KeyTandem 無法儲存規則：%@", error.localizedDescription)
        }
    }

    private static func defaultConfigurationURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base
            .appendingPathComponent("KeyLocale", isDirectory: true)
            .appendingPathComponent("rules.json", isDirectory: false)
    }
}
