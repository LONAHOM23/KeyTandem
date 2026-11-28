import AppKit
import SwiftUI

struct FolderShortcutSettingsView: View {
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var store: FolderShortcutStore
    @ObservedObject var hotKeys: GlobalHotKeyManager
    @Binding var search: String
    @State private var isDropTarget = false
    @State private var addMessage: AppText?
    @State private var shortcutFeedback: [UUID: AppText] = [:]
    @State private var pendingRemoval: FolderShortcut?

    private var visibleFolders: [FolderShortcut] {
        store.folders.filter {
            SettingsSearch.matches(search, values: [$0.folderName, $0.fallbackPath])
        }
    }

    var body: some View {
        let visibleFolders = visibleFolders
        VStack(spacing: 0) {
            SettingsListActions(
                count: search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? L10n.text("\(store.folders.count) 個資料夾")
                    : L10n.text("\(visibleFolders.count) / \(store.folders.count) 個資料夾")
            ) {
                Button(action: chooseFolders) {
                    Label(L10n.text("加入資料夾…"), systemImage: "plus")
                }
            }

            dropZone
                .padding(.horizontal, SettingsLayout.rowPadding)
                .padding(.bottom, 12)

            if let addMessage {
                Text(addMessage.localized)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsLayout.rowPadding)
                    .padding(.bottom, 10)
            }

            SettingsTable {
                columnHeaders
            } content: {
                ForEach(visibleFolders) { folder in
                    folderRow(folder)
                    if folder.id != visibleFolders.last?.id { Divider() }
                }
            }
            .overlay {
                if visibleFolders.isEmpty {
                    SettingsEmptyState(
                        symbol: store.folders.isEmpty ? "folder" : "magnifyingglass",
                        title: store.folders.isEmpty ? L10n.text("尚無資料夾") : L10n.text("找不到符合的資料夾"),
                        detail: store.folders.isEmpty ? L10n.text("拖入資料夾，或使用右上角的加入按鈕。") : L10n.text("試試其他名稱，或清除搜尋。")
                    )
                    .padding(.top, SettingsLayout.headerHeight)
                    .allowsHitTesting(false)
                }
            }
        }
        .alert(L10n.text("移除資料夾快捷鍵？"), isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { folder in
            Button(L10n.text("移除"), role: .destructive) {
                store.remove(id: folder.id)
                shortcutFeedback.removeValue(forKey: folder.id)
                pendingRemoval = nil
            }
            Button(L10n.text("取消"), role: .cancel) { pendingRemoval = nil }
        } message: { folder in
            Text(L10n.text("只會移除「\(folder.folderName)」的快捷設定，不會刪除資料夾或檔案。"))
        }
    }

    private var dropZone: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder.badge.plus")
            Text(isDropTarget ? L10n.text("放開以加入") : L10n.text("將資料夾拖到這裡"))
                .font(.callout)
            Spacer()
        }
        .foregroundStyle(isDropTarget ? Color.accentColor : Color.secondary)
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isDropTarget ? Color.accentColor.opacity(0.08) : Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(isDropTarget ? Color.accentColor : Color(nsColor: .separatorColor),
                              style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
        .dropDestination(for: URL.self) { urls, _ in
            addFolders(urls)
        } isTargeted: { isDropTarget = $0 }
    }

    private var columnHeaders: some View {
        HStack(spacing: SettingsLayout.spacing) {
            Text(L10n.text("啟用")).frame(width: SettingsLayout.enabledWidth)
            Text(L10n.text("資料夾"))
                .padding(.leading, SettingsLayout.iconSize + SettingsLayout.nameSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
            SettingsShortcutColumnTitle()
            Color.clear.frame(width: SettingsLayout.actionsWidth, height: 1)
        }
    }

    private func folderRow(_ folder: FolderShortcut) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: SettingsLayout.spacing) {
                Toggle(L10n.text("啟用「\(folder.folderName)」"), isOn: Binding(
                    get: { folder.enabled },
                    set: { store.setEnabled($0, for: folder.id) }
                ))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .frame(width: SettingsLayout.enabledWidth)
                .help(L10n.text("啟用此資料夾的快捷鍵"))

                HStack(spacing: SettingsLayout.nameSpacing) {
                    FolderRowIcon(path: folder.fallbackPath)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(folder.folderName)
                                .font(.system(size: 15, weight: .medium))
                                .lineLimit(1)
                            if !folder.enabled {
                                Text(L10n.text("已停用"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text(folder.fallbackPath)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .help(folder.fallbackPath)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ShortcutField(
                    shortcut: folder.shortcut,
                    targetName: folder.folderName,
                    onChange: { updateShortcut($0, for: folder) },
                    onError: { shortcutFeedback[folder.id] = $0 }
                )

                HStack(spacing: 8) {
                    Button { openFolder(folder) } label: {
                        Image(systemName: "folder")
                            .frame(width: SettingsLayout.actionWidth, height: SettingsLayout.actionHeight)
                    }
                    .help(L10n.text("立即打開"))
                    .accessibilityLabel(L10n.text("打開「\(folder.folderName)」"))
                    Button { pendingRemoval = folder } label: {
                        Image(systemName: "trash")
                            .frame(width: SettingsLayout.actionWidth, height: SettingsLayout.actionHeight)
                    }
                    .help(L10n.text("刪除資料夾快捷鍵"))
                    .accessibilityLabel(L10n.text("移除「\(folder.folderName)」的快捷鍵"))
                }
                .buttonStyle(.borderless)
                .frame(width: SettingsLayout.actionsWidth, alignment: .trailing)
            }
            .frame(minHeight: 38)

            if let status = shortcutStatus(for: folder) {
                SettingsRowStatus(message: status.message, isError: status.isError)
                    .padding(.leading, SettingsLayout.enabledWidth + SettingsLayout.spacing)
            }
        }
        .padding(.horizontal, SettingsLayout.rowPadding)
        .padding(.vertical, 10)
    }

    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.title = L10n.text("選擇要加入 KeyTandem 的資料夾")
        panel.prompt = L10n.text("加入")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false
        guard panel.runModal() == .OK else { return }
        addFolders(panel.urls)
    }

    @discardableResult
    private func addFolders(_ urls: [URL]) -> Bool {
        var addedCount = 0
        var duplicateCount = 0
        var errors: [AppText] = []
        for url in urls {
            do {
                if try store.addFolder(at: url) {
                    addedCount += 1
                } else {
                    duplicateCount += 1
                }
            } catch {
                let message: AppText = (error as? FolderShortcutStore.StoreError)?.message ?? "\(error.localizedDescription)"
                errors.append("\(url.lastPathComponent)：\(message)")
            }
        }
        let summary: AppText = "已加入 \(addedCount) 個，略過 \(duplicateCount) 個重複資料夾"
        if let error = errors.first {
            addMessage = addedCount > 0 ? "\(summary)\n\(error)" : error
        } else if addedCount > 0 {
            addMessage = duplicateCount > 0 ? summary : "已加入 \(addedCount) 個資料夾"
        } else if duplicateCount > 0 {
            addMessage = "這些資料夾已經加入"
        }
        if addedCount > 0 { search = "" }
        return addedCount > 0 || duplicateCount > 0
    }

    private func updateShortcut(_ shortcut: GlobalShortcut?, for folder: FolderShortcut) {
        guard let shortcut else {
            shortcutFeedback.removeValue(forKey: folder.id)
            store.setShortcut(nil, for: folder.id)
            return
        }
        switch hotKeys.availability(of: shortcut, excludingFolder: folder.id) {
        case .available:
            shortcutFeedback.removeValue(forKey: folder.id)
            store.setShortcut(shortcut, for: folder.id)
        case .unavailable(let message):
            shortcutFeedback[folder.id] = message
        }
    }

    private func shortcutStatus(for folder: FolderShortcut) -> (message: AppText, isError: Bool)? {
        if let feedback = shortcutFeedback[folder.id] { return (feedback, true) }
        guard store.resolvedURL(for: folder.id) != nil else { return ("找不到資料夾", true) }
        guard folder.shortcut != nil, folder.enabled else { return nil }
        switch hotKeys.folderRegistrationStates[folder.id] {
        case .active: return nil
        case .unavailable(let message): return (message, true)
        case nil: return ("啟用中…", false)
        }
    }

    private func openFolder(_ folder: FolderShortcut) {
        store.refreshLocations()
        guard let url = store.resolvedURL(for: folder.id) else {
            shortcutFeedback[folder.id] = "找不到資料夾"
            return
        }
        if NSWorkspace.shared.open(url) {
            shortcutFeedback.removeValue(forKey: folder.id)
        } else {
            shortcutFeedback[folder.id] = "無法打開資料夾"
        }
    }
}

private struct FolderRowIcon: View {
    let path: String
    @State private var loadedIcon: (path: String, image: NSImage)?

    var body: some View {
        let image = loadedIcon.flatMap { $0.path == path ? Image(nsImage: $0.image) : nil }
        (image ?? Image(systemName: "folder"))
            .resizable()
            .scaledToFit()
            .frame(width: SettingsLayout.iconSize, height: SettingsLayout.iconSize)
            .accessibilityHidden(true)
            .task(id: path) {
                guard loadedIcon?.path != path else { return }
                let image: NSImage = await withCheckedContinuation { continuation in
                    DispatchQueue.global(qos: .utility).async { [path] in
                        continuation.resume(returning: NSWorkspace.shared.icon(forFile: path))
                    }
                }
                guard !Task.isCancelled else { return }
                loadedIcon = (path, image)
            }
    }
}
