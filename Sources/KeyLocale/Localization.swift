import Combine
import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case traditional = "zh-Hant"
    case simplified = "zh-Hans"
    case english = "en"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .traditional: "繁體中文"
        case .simplified: "简体中文"
        case .english: "English"
        }
    }

    var developerProfileURL: URL {
        let address = switch self {
        case .traditional: "https://www.youtube.com/@LonaHom"
        case .simplified: "https://xhslink.cn/o/7ncB6esZNYj"
        case .english: "https://www.instagram.com/lonahom/"
        }
        return URL(string: address)!
    }
}

@MainActor
final class LanguageSettings: ObservableObject {
    static let shared = LanguageSettings()
    nonisolated static let preferenceKey = "InterfaceLanguage"
    private let defaults: UserDefaults

    @Published var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: Self.preferenceKey)
            NotificationCenter.default.post(name: .keyLocaleLanguageDidChange, object: self)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = AppLanguage(rawValue: defaults.string(forKey: Self.preferenceKey) ?? "") ?? .traditional
    }
}

extension Notification.Name {
    static let keyLocaleLanguageDidChange = Notification.Name("KeyLocaleLanguageDidChange")
}

// Keep messages untranslated until display so existing errors update with the UI.
// Interpolated names, paths and system errors are arguments, never translation keys.
struct AppText: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Equatable, Sendable {
    let key: String
    let arguments: [Argument]

    indirect enum Argument: Equatable, Sendable {
        case value(String)
        case message(AppText)

        func rendered(in language: AppLanguage) -> String {
            switch self {
            case .value(let value): value
            case .message(let message): message.rendered(in: language)
            }
        }
    }

    init(stringLiteral value: String) {
        key = value
        arguments = []
    }

    init(stringInterpolation: StringInterpolation) {
        key = stringInterpolation.key
        arguments = stringInterpolation.arguments
    }

    struct StringInterpolation: StringInterpolationProtocol {
        var key = ""
        var arguments: [Argument] = []

        init(literalCapacity: Int, interpolationCount: Int) {
            key.reserveCapacity(literalCapacity)
            arguments.reserveCapacity(interpolationCount)
        }

        mutating func appendLiteral(_ literal: String) {
            key += literal.replacingOccurrences(of: "%", with: "%%")
        }

        mutating func appendInterpolation<T>(_ value: T) {
            key += "%@"
            arguments.append(.value(String(describing: value)))
        }

        mutating func appendInterpolation(_ message: AppText) {
            key += "%@"
            arguments.append(.message(message))
        }
    }

    var localized: String {
        rendered(in: AppLanguage(rawValue: UserDefaults.standard.string(forKey: LanguageSettings.preferenceKey) ?? "") ?? .traditional)
    }

    func rendered(in language: AppLanguage) -> String {
        let template = switch language {
        case .traditional: key
        case .simplified: L10n.simplified[key] ?? key
        case .english: L10n.english[key] ?? key
        }
        guard !arguments.isEmpty else { return template }
        return String(format: template, locale: Locale(identifier: language.rawValue), arguments: arguments.map { $0.rendered(in: language) })
    }
}

enum L10n {
    static func text(_ message: AppText) -> String { message.localized }

    static let simplified: [String: String] = [
        "KeyTandem 本身不需要加入輸入法規則。": "KeyTandem 本身不需要添加输入法规则。",
        "清除搜尋": "清除搜索",
        "「%@」的快捷鍵": "「%@」的快捷键",
        "清除快捷鍵": "清除快捷键",
        "清除「%@」的快捷鍵": "清除「%@」的快捷键",
        "累計使用": "累计使用",
        "開發者": "开发者",
        "輸入法切換": "输入法切换",
        "App 開啟": "App 打开",
        "資料夾開啟": "文件夹打开",
        "%@ 次": "%@ 次",
        "搜尋 App": "搜索 App",
        "搜尋": "搜索",
        "%@ 個 App": "%@ 个 App",
        "%@ / %@ 個 App": "%@ / %@ 个 App",
        "加入 App…": "添加 App…",
        "加入剛才的 App：%@": "添加刚才的 App：%@",
        "沒有可用的輸入法，請先在 macOS 設定中加入。": "没有可用的输入法，请先在 macOS 设置中添加。",
        "找不到符合的 App": "找不到匹配的 App",
        "加入 App，設定輸入法與開啟快捷鍵。": "添加 App，设置输入法与打开快捷键。",
        "試試其他名稱，或清除搜尋。": "试试其他名称，或清除搜索。",
        "移除 App 規則？": "移除 App 规则？",
        "移除": "移除",
        "取消": "取消",
        "只會移除「%@」的設定，不會刪除 App。": "只会移除「%@」的设置，不会删除 App。",
        "啟用": "启用",
        "自動輸入法": "自动输入法",
        "開啟快捷鍵": "打开快捷键",
        "啟用「%@」": "启用「%@」",
        "啟用此 App 的輸入法規則與快捷鍵": "启用此 App 的输入法规则与快捷键",
        "已停用": "已停用",
        "「%@」的輸入法": "「%@」的输入法",
        "移除「%@」的規則": "移除「%@」的规则",
        "選擇要加入的 App": "选择要添加的 App",
        "已加入 %@ 個 App，略過 %@ 個已有規則": "已添加 %@ 个 App，跳过 %@ 个已有规则",
        "%@；%@ 個項目不是有效的 App": "%@；%@ 个项目不是有效的 App",
        "找不到目前 App 或輸入法，請先切換到要加入的 App。": "找不到当前 App 或输入法，请先切换到要添加的 App。",
        "已設定「%@」的輸入法": "已设置「%@」的输入法",
        "搜尋資料夾或路徑": "搜索文件夹或路径",
        "%@ 個資料夾": "%@ 个文件夹",
        "%@ / %@ 個資料夾": "%@ / %@ 个文件夹",
        "找不到符合的資料夾": "找不到匹配的文件夹",
        "拖入資料夾，或使用右上角的加入按鈕。": "拖入文件夹，或使用右上角的添加按钮。",
        "移除資料夾快捷鍵？": "移除文件夹快捷键？",
        "只會移除「%@」的快捷設定，不會刪除資料夾或檔案。": "只会移除「%@」的快捷设置，不会删除文件夹或文件。",
        "將資料夾拖到這裡": "将文件夹拖到这里",
        "啟用此資料夾的快捷鍵": "启用此文件夹的快捷键",
        "打開「%@」": "打开「%@」",
        "移除「%@」的快捷鍵": "移除「%@」的快捷键",
        "無法打開資料夾": "无法打开文件夹",
        "App 規則": "App 规则",
        "資料夾快捷鍵": "文件夹快捷键",
        "管理項目": "管理项目",
        "重新讀取": "重新读取",
        "切換": "切换",
        "資料夾": "文件夹",
        "使用統計": "使用统计",
        "尚無 App 規則": "暂无 App 规则",
        "加入剛才的 App": "添加刚才的 App",
        "輸入法": "输入法",
        "不可用：%@": "不可用：%@",
        "刪除規則": "删除规则",
        "快捷鍵": "快捷键",
        "啟用中…": "启用中…",
        "尚無資料夾": "暂无文件夹",
        "加入資料夾…": "添加文件夹…",
        "放開以加入": "松开以添加",
        "拖入資料夾": "拖入文件夹",
        "立即打開": "立即打开",
        "刪除資料夾快捷鍵": "删除文件夹快捷键",
        "選擇要加入 KeyTandem 的資料夾": "选择要添加到 KeyTandem 的文件夹",
        "加入": "添加",
        "已加入 %@ 個，略過 %@ 個重複資料夾": "已添加 %@ 个，跳过 %@ 个重复文件夹",
        "已加入 %@ 個資料夾": "已添加 %@ 个文件夹",
        "這些資料夾已經加入": "这些文件夹已经添加",
        "找不到資料夾": "找不到文件夹",
        "點一下後按快捷鍵；Delete 可清除，Esc 可取消": "点击后按快捷键；Delete 可清除，Esc 可取消",
        "請按快捷鍵…": "请按快捷键…",
        "請至少搭配 Control、Option、Shift 或 Command": "请至少搭配 Control、Option、Shift 或 Command",
        "單獨 Control 可能被目前 App 當成文字指令，請再搭配 Option 或 Command": "单独 Control 可能被当前 App 当成文字指令，请再搭配 Option 或 Command",
        "這個按鍵目前不支援，請改用字母、數字或常用按鍵": "这个按键目前不支持，请改用字母、数字或常用按键",
        "設定快捷鍵": "设置快捷键",
        "無法啟用全域快捷鍵（%@）": "无法启用全局快捷键（%@）",
        "已由「%@」使用": "已由「%@」使用",
        "已被 macOS 或其他 App 佔用": "已被 macOS 或其他 App 占用",
        "無法註冊這組快捷鍵（%@）": "无法注册这组快捷键（%@）",
        "註冊失敗（%@）": "注册失败（%@）",
        "只能加入資料夾": "只能添加文件夹",
        "無法保存資料夾位置": "无法保存文件夹位置",
        "無法儲存資料夾快捷鍵": "无法保存文件夹快捷键",
        "無法讀取資料夾快捷鍵，原檔案已保留。修復檔案後請重新讀取。\n%@\n%@": "无法读取文件夹快捷键，原文件已保留。修复文件后请重新读取。\n%@\n%@",
        "資料夾快捷鍵未儲存，本次變更未套用。\n%@": "文件夹快捷键未保存，本次更改未应用。\n%@",
        "無法讀取 App 規則，原檔案已保留。修復檔案後請重新讀取。\n%@\n%@": "无法读取 App 规则，原文件已保留。修复文件后请重新读取。\n%@\n%@",
        "App 規則未儲存，本次變更未套用。\n%@": "App 规则未保存，本次更改未应用。\n%@",
        "無法更新登入啟動：%@": "无法更新登录启动：%@",
        "等待 App 切換": "等待 App 切换",
        "%@：未設定規則": "%@：未设置规则",
        "正在切換 %@…": "正在切换 %@…",
        "%@：切換失敗": "%@：切换失败",
        "結束 KeyTandem": "退出 KeyTandem",
        "視窗": "窗口",
        "關閉視窗": "关闭窗口",
        "設定讀寫失敗：查看詳情…": "设置读写失败：查看详情…",
        "累計自動切換：%@ 次": "累计自动切换：%@ 次",
        "累計快捷開啟 App：%@ 次": "累计快捷打开 App：%@ 次",
        "累計快捷開啟資料夾：%@ 次": "累计快捷打开文件夹：%@ 次",
        "尚無規則": "暂无规则",
        "規則": "规则",
        "管理規則…": "管理规则…",
        "登入時自動啟動（等待系統批准）": "登录时自动启动（等待系统批准）",
        "登入時自動啟動": "登录时自动启动",
        "打開登入項目設定…": "打开登录项设置…",
        "找不到目前 App": "找不到当前 App",
        "將「%@」設為「%@」": "将「%@」设为「%@」",
        "指定「%@」的輸入法": "指定「%@」的输入法",
        "介面語言": "界面语言",
    ]
}
