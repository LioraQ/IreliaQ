import Foundation

enum DisplayMode: String, CaseIterable {
    case download   // 仅下载
    case upload     // 仅上传
    case both       // 上传 + 下载

    var title: String {
        switch self {
        case .download: return "仅下载"
        case .upload:   return "仅上传"
        case .both:     return "上传 + 下载"
        }
    }
}

final class Settings {
    static let shared = Settings()
    private let defaults = UserDefaults.standard
    private enum Key {
        static let displayMode = "displayMode"
        static let showArrows = "showArrows"
        static let playSound = "playSound"
        static let showPerAppSpeed = "showPerAppSpeed"
        static let hiddenApps = "hiddenApps"
        static let onlyAbove1M = "onlyAbove1M"
        static let perApp50K = "perApp50K"
        static let showHeroBackground = "showHeroBackground"
        static let heroBackgroundAsked = "heroBackgroundAsked"
        static let heroBackgroundOpacity = "heroBackgroundOpacity"
    }

    var displayMode: DisplayMode {
        get {
            let raw = defaults.string(forKey: Key.displayMode) ?? DisplayMode.download.rawValue
            return DisplayMode(rawValue: raw) ?? .download
        }
        set { defaults.set(newValue.rawValue, forKey: Key.displayMode) }
    }

    /// 关闭成功时是否播放提示音（默认开启）
    var playSound: Bool {
        get {
            if defaults.object(forKey: Key.playSound) == nil { return true }
            return defaults.bool(forKey: Key.playSound)
        }
        set { defaults.set(newValue, forKey: Key.playSound) }
    }

    /// 是否显示 ↑ ↓ 箭头（默认显示）
    var showArrows: Bool {
        get {
            if defaults.object(forKey: Key.showArrows) == nil { return true }
            return defaults.bool(forKey: Key.showArrows)
        }
        set { defaults.set(newValue, forKey: Key.showArrows) }
    }

    /// 是否在每个程序行显示该程序当前的上传/下载速度（默认关闭）
    var showPerAppSpeed: Bool {
        get { defaults.bool(forKey: Key.showPerAppSpeed) }
        set { defaults.set(newValue, forKey: Key.showPerAppSpeed) }
    }

    /// 仅当网速大于 1 MB/s 时才在状态栏显示（默认关闭，走 50 KB 阈值）
    var onlyAbove1M: Bool {
        get { defaults.bool(forKey: Key.onlyAbove1M) }
        set { defaults.set(newValue, forKey: Key.onlyAbove1M) }
    }

    /// 每个程序网速低于 50 KB/s 时是否留空（默认开启）
    var perApp50K: Bool {
        get {
            if defaults.object(forKey: Key.perApp50K) == nil { return true }
            return defaults.bool(forKey: Key.perApp50K)
        }
        set { defaults.set(newValue, forKey: Key.perApp50K) }
    }

    /// 是否在每个页面背后显示很淡的艾瑞莉娅背景图（默认开启）
    var showHeroBackground: Bool {
        get {
            if defaults.object(forKey: Key.showHeroBackground) == nil { return true }
            return defaults.bool(forKey: Key.showHeroBackground)
        }
        set { defaults.set(newValue, forKey: Key.showHeroBackground) }
    }

    /// 第一次打开时是否已经问过「要不要显示背景图」
    var heroBackgroundAsked: Bool {
        get { defaults.bool(forKey: Key.heroBackgroundAsked) }
        set { defaults.set(newValue, forKey: Key.heroBackgroundAsked) }
    }

    /// 背景图的深浅（0～100，默认 8，对应 8% 不透明度）
    var heroBackgroundOpacity: Double {
        get {
            if defaults.object(forKey: Key.heroBackgroundOpacity) == nil { return 8 }
            return min(100, max(0, defaults.double(forKey: Key.heroBackgroundOpacity)))
        }
        set { defaults.set(min(100, max(0, newValue)), forKey: Key.heroBackgroundOpacity) }
    }

    /// 被隐藏的程序：key -> 显示名
    var hiddenApps: [String: String] {
        get { defaults.dictionary(forKey: Key.hiddenApps) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: Key.hiddenApps) }
    }

    func isHidden(_ app: AppProcess) -> Bool {
        hiddenApps[app.hideKey] != nil
    }

    func hide(_ app: AppProcess) {
        var list = hiddenApps
        list[app.hideKey] = app.name
        hiddenApps = list
    }

    func unhide(_ key: String) {
        var list = hiddenApps
        list.removeValue(forKey: key)
        hiddenApps = list
    }
}

extension AppProcess {
    /// 用于持久化隐藏状态的唯一键
    var hideKey: String {
        bundleID.isEmpty ? id : bundleID
    }
}
