import Foundation
import InputSourceBridge

protocol SwitchInputSources {
    func currentSourceID() -> String?
    func selectStatus(sourceID: String) -> Int32
    func enabledSources() -> [InputSourceDescriptor]
}

final class InputSourceManager: SwitchInputSources {
    func enabledSources() -> [InputSourceDescriptor] {
        let rawSources = AISCopyEnabledInputSources()
        var seen = Set<String>()

        return rawSources.compactMap { raw in
            guard let identifier = raw["id"],
                  let name = raw["name"],
                  seen.insert(identifier).inserted else {
                return nil
            }
            return InputSourceDescriptor(id: identifier, name: name)
        }
        .sorted { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    func currentSourceID() -> String? {
        AISCopyCurrentInputSourceID()
    }

    func currentSource() -> InputSourceDescriptor? {
        guard let identifier = currentSourceID() else { return nil }
        return enabledSources().first(where: { $0.id == identifier })
            ?? InputSourceDescriptor(id: identifier, name: identifier)
    }

    @discardableResult
    func select(sourceID: String) -> Bool {
        selectStatus(sourceID: sourceID) == 0
    }

    func selectStatus(sourceID: String) -> Int32 {
        AISSelectInputSource(sourceID)
    }
}
