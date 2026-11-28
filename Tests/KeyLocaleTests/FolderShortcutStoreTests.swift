import XCTest
@testable import KeyLocale

@MainActor
final class FolderShortcutStoreTests: XCTestCase {
    func testFolderBookmarkAndShortcutPersist() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let folderURL = temporaryDirectory.appendingPathComponent("Work", isDirectory: true)
        let configurationURL = temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let store = FolderShortcutStore(configurationURL: configurationURL)

        XCTAssertTrue(try store.addFolder(at: folderURL))
        let folder = try XCTUnwrap(store.folders.first)
        let shortcut = GlobalShortcut(
            keyCode: 35,
            key: "P",
            modifiers: [.control, .option]
        )
        store.setShortcut(shortcut, for: folder.id)

        let reloaded = FolderShortcutStore(configurationURL: configurationURL)
        XCTAssertEqual(reloaded.folders.first?.shortcut, shortcut)
        XCTAssertEqual(reloaded.resolvedURL(for: folder.id)?.standardizedFileURL, folderURL.standardizedFileURL)
    }

    func testDuplicateFolderIsIgnored() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let folderURL = temporaryDirectory.appendingPathComponent("Samples", isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let store = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )

        XCTAssertTrue(try store.addFolder(at: folderURL))
        XCTAssertFalse(try store.addFolder(at: folderURL))
        XCTAssertEqual(store.folders.count, 1)
    }

    func testBookmarkFollowsFolderRenamedOnSameVolume() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let originalURL = temporaryDirectory.appendingPathComponent("Before", isDirectory: true)
        let renamedURL = temporaryDirectory.appendingPathComponent("After", isDirectory: true)
        try FileManager.default.createDirectory(at: originalURL, withIntermediateDirectories: true)
        let store = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )
        XCTAssertTrue(try store.addFolder(at: originalURL))
        let id = try XCTUnwrap(store.folders.first?.id)

        try FileManager.default.moveItem(at: originalURL, to: renamedURL)

        XCTAssertEqual(store.resolvedURL(for: id)?.standardizedFileURL, renamedURL.standardizedFileURL)
    }

    func testMissingFolderDoesNotResolve() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        let folderURL = temporaryDirectory.appendingPathComponent("Temporary", isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let store = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )
        XCTAssertTrue(try store.addFolder(at: folderURL))
        let id = try XCTUnwrap(store.folders.first?.id)

        try FileManager.default.removeItem(at: folderURL)

        XCTAssertNil(store.resolvedURL(for: id))
    }

    func testFilesAreRejected() throws {
        let temporaryDirectory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
        let fileURL = temporaryDirectory.appendingPathComponent("notes.txt")
        try Data("test".utf8).write(to: fileURL)
        let store = FolderShortcutStore(
            configurationURL: temporaryDirectory.appendingPathComponent("folder-shortcuts.json")
        )

        XCTAssertThrowsError(try store.addFolder(at: fileURL))
        XCTAssertTrue(store.folders.isEmpty)
    }

    private func makeTemporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func testCorruptFileIsNotOverwrittenByAddingFolder() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("folders.json")
        let damaged = Data("[{broken".utf8)
        try damaged.write(to: url)
        let store = FolderShortcutStore(configurationURL: url)
        XCTAssertNotNil(store.errorMessage)
        XCTAssertThrowsError(try store.addFolder(at: directory))
        XCTAssertTrue(store.folders.isEmpty)
        XCTAssertEqual(try Data(contentsOf: url), damaged)
        try Data("[]".utf8).write(to: url)
        store.reload()
        XCTAssertNil(store.errorMessage)
        XCTAssertTrue(try store.addFolder(at: directory))
    }

    func testFailedAddDoesNotReportSuccessOrPublishFolder() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("folders.json")
        let store = FolderShortcutStore(configurationURL: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        XCTAssertThrowsError(try store.addFolder(at: directory))
        XCTAssertTrue(store.folders.isEmpty)
        XCTAssertNotNil(store.errorMessage)
        try FileManager.default.removeItem(at: url)
        XCTAssertTrue(try store.addFolder(at: directory))
        XCTAssertNil(store.errorMessage)
        XCTAssertEqual(FolderShortcutStore(configurationURL: url).folders.count, 1)
    }

    func testFailedShortcutEditPreservesPreviousConfiguration() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("folders.json")
        let store = FolderShortcutStore(configurationURL: url)
        try store.addFolder(at: directory)
        let before = store.folders
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        store.setShortcut(GlobalShortcut(keyCode: 13, key: "W", modifiers: [.option]), for: before[0].id)
        XCTAssertEqual(store.folders, before)
        XCTAssertNotNil(store.errorMessage)
    }

    func testRenamedFolderMetadataIsRefreshedAndPersisted() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let before = directory.appendingPathComponent("Before", isDirectory: true)
        let after = directory.appendingPathComponent("After", isDirectory: true)
        try FileManager.default.createDirectory(at: before, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("folders.json")
        let store = FolderShortcutStore(configurationURL: url)
        try store.addFolder(at: before)
        try FileManager.default.moveItem(at: before, to: after)
        let id = store.folders[0].id
        XCTAssertEqual(store.resolvedURL(for: id)?.standardizedFileURL, after.standardizedFileURL)
        XCTAssertEqual(store.folders[0].folderName, "Before")
        store.refreshLocations()
        XCTAssertEqual(FolderShortcutStore(configurationURL: url).folders[0].folderName, "After")
    }
}
