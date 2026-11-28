import AppKit
import Combine

@MainActor
final class SettingsNavigation: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case applications
        case folders

        var id: Self { self }

        var title: AppText {
            switch self {
            case .applications: "App 規則"
            case .folders: "資料夾快捷鍵"
            }
        }

        var searchPrompt: AppText {
            switch self {
            case .applications: "搜尋 App"
            case .folders: "搜尋資料夾或路徑"
            }
        }
    }

    @Published var section: Section = .applications
    @Published var appSearch = ""
    @Published var folderSearch = ""
}

@MainActor
final class SettingsToolbar: NSObject, NSToolbarDelegate, NSSearchFieldDelegate {
    private static let sectionsID = NSToolbarItem.Identifier("SettingsSections")
    private static let searchID = NSToolbarItem.Identifier("SettingsSearch")
    private static let languageID = NSToolbarItem.Identifier("SettingsLanguage")

    private let navigation: SettingsNavigation
    private var subscriptions = Set<AnyCancellable>()
    private let sections = NSSegmentedControl()
    let search = NSSearchField()
    private let languages = NSPopUpButton(frame: .zero, pullsDown: false)

    init(navigation: SettingsNavigation) {
        self.navigation = navigation
        super.init()

        sections.segmentCount = SettingsNavigation.Section.allCases.count
        sections.trackingMode = .selectOne
        sections.segmentStyle = .automatic
        sections.controlSize = .large
        sections.target = self
        sections.action = #selector(selectSection)
        for index in SettingsNavigation.Section.allCases.indices {
            sections.setWidth(118, forSegment: index)
        }

        search.controlSize = .large
        search.sendsSearchStringImmediately = true
        search.delegate = self
        search.target = self
        search.action = #selector(updateQuery)

        languages.cell = CompactLanguageCell(textCell: "", pullsDown: false)
        languages.controlSize = .regular
        languages.isBordered = false
        languages.addItems(withTitles: AppLanguage.allCases.map(\.title))
        languages.target = self
        languages.action = #selector(selectLanguage)

        navigation.$section.sink { [weak self] section in
            self?.syncSection(section)
        }.store(in: &subscriptions)
        navigation.$appSearch.sink { [weak self] text in
            if self?.navigation.section == .applications { self?.syncQuery(text) }
        }.store(in: &subscriptions)
        navigation.$folderSearch.sink { [weak self] text in
            if self?.navigation.section == .folders { self?.syncQuery(text) }
        }.store(in: &subscriptions)
        refreshLabels()
    }

    func install(in window: NSWindow) {
        let toolbar = NSToolbar(identifier: "KeyLocaleSettingsToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .line
        window.toolbar = toolbar
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.sectionsID, .flexibleSpace, Self.searchID, .space, Self.languageID]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar: Bool
    ) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: identifier)
        switch identifier {
        case Self.sectionsID:
            item.label = L10n.text("管理項目")
            item.view = slot(for: sections, width: 244)
            item.isNavigational = true
        case Self.searchID:
            item.label = L10n.text("搜尋")
            item.view = slot(for: search, width: 220)
        case Self.languageID:
            item.label = L10n.text("介面語言")
            item.view = slot(for: languages, width: 112)
        default:
            return nil
        }
        // The controls draw their native bezel. Don't put another capsule behind it.
        item.isBordered = false
        return item
    }

    func refreshLabels(in toolbar: NSToolbar? = nil) {
        for (index, section) in SettingsNavigation.Section.allCases.enumerated() {
            sections.setLabel(section.title.localized, forSegment: index)
        }
        sections.setAccessibilityLabel(L10n.text("管理項目"))
        languages.setAccessibilityLabel(L10n.text("介面語言"))
        languages.toolTip = L10n.text("介面語言")
        languages.selectItem(withTitle: LanguageSettings.shared.language.title)
        syncSection(navigation.section)
        for item in toolbar?.items ?? [] {
            switch item.itemIdentifier {
            case Self.sectionsID: item.label = L10n.text("管理項目")
            case Self.searchID: item.label = L10n.text("搜尋")
            case Self.languageID: item.label = L10n.text("介面語言")
            default: break
            }
        }
    }

    private func slot(for control: NSControl, width: CGFloat) -> NSView {
        let slot = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 34))
        control.translatesAutoresizingMaskIntoConstraints = false
        slot.addSubview(control)
        NSLayoutConstraint.activate([
            slot.widthAnchor.constraint(equalToConstant: width),
            slot.heightAnchor.constraint(equalToConstant: 34),
            control.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
            control.trailingAnchor.constraint(equalTo: slot.trailingAnchor),
            control.centerYAnchor.constraint(equalTo: slot.centerYAnchor),
        ])
        return slot
    }

    private func syncSection(_ section: SettingsNavigation.Section) {
        sections.selectedSegment = SettingsNavigation.Section.allCases.firstIndex(of: section) ?? 0
        search.placeholderString = section.searchPrompt.localized
        search.setAccessibilityLabel(section.searchPrompt.localized)
        syncQuery(section == .applications ? navigation.appSearch : navigation.folderSearch)
    }

    private func syncQuery(_ text: String) {
        if search.stringValue != text { search.stringValue = text }
    }

    @objc private func selectSection() {
        let index = sections.selectedSegment
        let choices = SettingsNavigation.Section.allCases
        guard choices.indices.contains(index), navigation.section != choices[index] else { return }
        navigation.section = choices[index]
    }

    @objc private func selectLanguage() {
        let index = languages.indexOfSelectedItem
        let choices = AppLanguage.allCases
        guard choices.indices.contains(index) else { return }
        LanguageSettings.shared.language = choices[index]
    }

    func controlTextDidChange(_ notification: Notification) {
        updateQuery()
    }

    @objc private func updateQuery() {
        let text = search.stringValue
        switch navigation.section {
        case .applications: if navigation.appSearch != text { navigation.appSearch = text }
        case .folders: if navigation.folderSearch != text { navigation.folderSearch = text }
        }
    }
}

@MainActor
private final class CompactLanguageCell: NSPopUpButtonCell {
    func contentFrame(in bounds: NSRect) -> NSRect {
        guard let font, !title.isEmpty else { return bounds }
        let textWidth = (title as NSString).size(withAttributes: [.font: font]).width
        let nativeInsets = bounds.width - titleRect(forBounds: bounds).width
        let width = min(bounds.width, ceil(textWidth) + nativeInsets + 2)
        return NSRect(x: bounds.minX, y: bounds.minY, width: width, height: bounds.height)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
        // Tighten the native drawing without moving the label or shrinking the hit area.
        super.draw(withFrame: contentFrame(in: cellFrame), in: controlView)
    }
}
