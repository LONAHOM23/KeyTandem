import Combine
import Foundation

@MainActor
final class FolderShortcutStore: ObservableObject {
    enum StoreError: LocalizedError {
        case notFolder
        case bookmarkCreationFailed
        case saveFailed(AppText)

        var errorDescription: String? { message.localized }

        var message: AppText {
            switch self {
            case .notFolder: "只能加入資料夾"
            case .bookmarkCreationFailed: "無法保存資料夾位置"
            case .saveFailed(let message): message
            }
        }
    }

    @Published private(set) var folders: [FolderShortcut] = []
    @Published private(set) var errorMessage: AppText?

    private let configurationURL: URL
    private var loadFailed = false

    init(configurationURL: URL? = nil) {
        self.configurationURL = configurationURL ?? Self.defaultConfigurationURL()
        load()
    }

    @discardableResult
    func addFolder(at url: URL) throws -> Bool {
        let normalizedURL = url.standardizedFileURL
        let values = try? normalizedURL.resourceValues(forKeys: [.isDirectoryKey])
        guard values?.isDirectory == true else {
            throw StoreError.notFolder
        }

        if folders.contains(where: { resolvedURL(for: $0.id)?.standardizedFileURL == normalizedURL }) {
            return false
        }

        let bookmarkData: Data
        do {
            bookmarkData = try normalizedURL.bookmarkData(
                options: [],
                includingResourceValuesForKeys: [.isDirectoryKey],
                relativeTo: nil
            )
        } catch {
            throw StoreError.bookmarkCreationFailed
        }

        var updated = folders
        updated.append(FolderShortcut(
            id: UUID(),
            folderName: normalizedURL.lastPathComponent,
            bookmarkData: bookmarkData,
            fallbackPath: normalizedURL.path,
            enabled: true,
            shortcut: nil
        ))
        guard commit(updated) else {
            throw StoreError.saveFailed(errorMessage ?? "無法儲存資料夾快捷鍵")
        }
        return true
    }

    func folder(withID id: UUID) -> FolderShortcut? {
        folders.first { $0.id == id }
    }

    func setEnabled(_ enabled: Bool, for id: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        var updated = folders
        updated[index].enabled = enabled
        commit(updated)
    }

    func setShortcut(_ shortcut: GlobalShortcut?, for id: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        var updated = folders
        updated[index].shortcut = shortcut
        commit(updated)
    }

    func remove(id: UUID) {
        commit(folders.filter { $0.id != id })
    }

    func resolvedURL(for id: UUID) -> URL? {
        guard let folder = folder(withID: id) else { return nil }
        return resolvedLocation(for: folder)?.url
    }

    // Resolving a URL is also used while rendering rows; keep that path read-only.
    @discardableResult
    func refreshLocations() -> Set<UUID> {
        var updated = folders
        var available: Set<UUID> = []
        for index in updated.indices {
            guard let location = resolvedLocation(for: updated[index]) else { continue }
            available.insert(updated[index].id)
            guard location.isStale || location.url.path != updated[index].fallbackPath,
                  let bookmark = try? location.url.bookmarkData(
                    options: [], includingResourceValuesForKeys: [.isDirectoryKey], relativeTo: nil
                  ) else { continue }
            updated[index].bookmarkData = bookmark
            updated[index].fallbackPath = location.url.path
            updated[index].folderName = location.url.lastPathComponent
        }
        if updated != folders {
            commit(updated, notify: false)
        }
        return available
    }

    private func resolvedLocation(for folder: FolderShortcut) -> (url: URL, isStale: Bool)? {
        var isStale = false

        if let resolved = try? URL(
            resolvingBookmarkData: folder.bookmarkData,
            options: [.withoutUI, .withoutMounting],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ), folderExists(at: resolved) {
            return (resolved, isStale)
        }

        let fallback = URL(fileURLWithPath: folder.fallbackPath, isDirectory: true)
        return folderExists(at: fallback) ? (fallback, true) : nil
    }

    private func folderExists(at url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    func reload() {
        load()
        if !loadFailed {
            NotificationCenter.default.post(name: .keyLocaleFolderShortcutsDidChange, object: self)
        }
    }

    private func load() {
        do {
            let data = try Data(contentsOf: configurationURL)
            folders = normalized(try JSONDecoder().decode([FolderShortcut].self, from: data))
            loadFailed = false
            errorMessage = nil
        } catch CocoaError.fileReadNoSuchFile {
            folders = []
            loadFailed = false
            errorMessage = nil
        } catch {
            loadFailed = true
            errorMessage = "無法讀取資料夾快捷鍵，原檔案已保留。修復檔案後請重新讀取。\n\(configurationURL.path)\n\(error.localizedDescription)"
        }
    }

    private func normalized(_ proposed: [FolderShortcut]) -> [FolderShortcut] {
        var seen = Set<UUID>()
        return proposed.filter { seen.insert($0.id).inserted }
    }

    @discardableResult
    private func commit(_ proposed: [FolderShortcut], notify: Bool = true) -> Bool {
        guard !loadFailed else { return false }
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
            folders = updated
            errorMessage = nil
            if notify {
                NotificationCenter.default.post(name: .keyLocaleFolderShortcutsDidChange, object: self)
            }
            return true
        } catch {
            errorMessage = "資料夾快捷鍵未儲存，本次變更未套用。\n\(error.localizedDescription)"
            NSLog("KeyTandem 無法儲存資料夾快捷鍵：%@", error.localizedDescription)
            return false
        }
    }

    private static func defaultConfigurationURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base
            .appendingPathComponent("KeyLocale", isDirectory: true)
            .appendingPathComponent("folder-shortcuts.json", isDirectory: false)
    }
}
