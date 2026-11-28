import Foundation

struct GlobalShortcut: Codable, Equatable, Hashable {
    enum Modifier: String, Codable, CaseIterable {
        case control
        case option
        case shift
        case command

        var symbol: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .shift: "⇧"
            case .command: "⌘"
            }
        }
    }

    let keyCode: UInt32
    let key: String
    let modifiers: Set<Modifier>

    var displayName: String {
        let orderedModifiers: [Modifier] = [.control, .option, .shift, .command]
        return orderedModifiers
            .filter(modifiers.contains)
            .map(\.symbol)
            .joined() + key
    }
}

struct AppRule: Codable, Equatable, Identifiable {
    var id: String { applicationIdentifier }
    var applicationIdentifier: String
    var applicationName: String
    var inputSourceID: String
    var enabled: Bool
    var shortcut: GlobalShortcut? = nil
}

struct FolderShortcut: Codable, Equatable, Identifiable {
    let id: UUID
    var folderName: String
    var bookmarkData: Data
    var fallbackPath: String
    var enabled: Bool
    var shortcut: GlobalShortcut?
}

struct InputSourceDescriptor: Equatable, Hashable, Identifiable {
    let id: String
    let name: String
}

extension Notification.Name {
    static let keyLocaleRulesDidChange = Notification.Name("KeyLocaleRulesDidChange")
    static let keyLocaleFolderShortcutsDidChange = Notification.Name("KeyLocaleFolderShortcutsDidChange")
}
