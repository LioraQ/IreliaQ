import AppKit
import Darwin

/// 子进程信息
struct ChildProcess: Identifiable {
    let id: pid_t          // pid
    let name: String
    let memory: UInt64     // bytes, 0 = 未知
}

/// 一个第三方 App 的汇总（主进程 + 所有子进程）
struct AppProcess: Identifiable {
    let id: String          // app bundle 根路径
    let name: String
    let bundleID: String
    let icon: NSImage?
    let hasWindow: Bool
    let totalMemory: UInt64
    let mainPID: pid_t
    let children: [ChildProcess]
    /// 标记本应用自身，界面上不提供关闭操作
    var isSelf: Bool = false
}

enum ProcessManager {

    /// 读取每个进程的瞬时 CPU 占用（%，相对单核，可能大于 100）。
    /// 用两次采样求区间值（ps 的 pcpu 是进程生命周期平均值，会漏掉刚启动的程序）。
    /// 仅在用户点开 CPU 排行时调用一次，不轮询。
    static func cpuUsageByPID() -> [pid_t: Double] {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/top")
        task.arguments = ["-l", "2", "-n", "150", "-s", "1", "-stats", "pid,cpu", "-o", "cpu"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return [:] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()

        var map: [pid_t: Double] = [:]
        guard let text = String(data: data, encoding: .utf8) else { return map }

        // 取最后一段（第二次采样）的进程列表
        let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        var start = 0
        for (i, line) in lines.enumerated() where line.hasPrefix("PID") { start = i + 1 }

        for line in lines[start...] {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count >= 2,
                  let pid = pid_t(parts[0]),
                  let cpu = Double(parts[1]) else { break }
            map[pid] = cpu
        }
        return map
    }

    /// 按 App 汇总 CPU 占用，返回按占用降序排列的结果
    static func cpuRanking() -> [(app: AppProcess, cpu: Double)] {
        let result = listThirdPartyApps()
        let cpuMap = cpuUsageByPID()
        let all = result.windowed + result.background
        var ranked: [(app: AppProcess, cpu: Double)] = []
        for app in all {
            var total = cpuMap[app.mainPID] ?? 0
            for child in app.children { total += cpuMap[child.id] ?? 0 }
            ranked.append((app, total))
        }
        ranked.sort { $0.cpu > $1.cpu }
        return Array(ranked.prefix(12))
    }

    /// 只在用户打开面板时调用一次，不做任何后台轮询。
    /// 返回 (有窗口的程序, 无窗口的程序)，各自按总内存从高到低排序。
    static func listThirdPartyApps() -> (windowed: [AppProcess], background: [AppProcess]) {
        struct Group {
            var root: String
            var name: String
            var bundleID: String
            var totalMemory: UInt64 = 0
            var children: [ChildProcess] = []
            var hasMainProcess = false
            var hasWindow = false
            var mainPID: pid_t = 0
        }

        var groups: [String: Group] = [:]
        var iconCache: [String: NSImage] = [:]
        var bundleIdCache: [String: String] = [:]

        for p in allProcesses() {
            guard let root = appRoot(of: p.path) else { continue }
            guard isUserApp(root) else { continue }

            if groups[root] == nil {
                let info = bundleInfo(root)
                groups[root] = Group(root: root,
                                     name: info.name,
                                     bundleID: info.bundleID)
                bundleIdCache[root] = info.bundleID
                iconCache[root] = NSWorkspace.shared.icon(forFile: root)
            }

            var g = groups[root]!
            g.totalMemory &+= p.memory

            let runningApp = NSRunningApplication(processIdentifier: p.pid)

            // 主进程：位于 .app/Contents/MacOS/ 下
            let mainPrefix = root + "Contents/MacOS/"
            let isMain = p.path.hasPrefix(mainPrefix)
            if isMain { g.hasMainProcess = true; g.mainPID = p.pid }

            // 优先使用系统提供的本地化名称（例如 豆包 / 微信输入法 / 腾讯应用宝）
            if let localized = runningApp?.localizedName,
               !localized.isEmpty,
               isMain || g.name.isEmpty {
                g.name = localized
            }

            if runningApp?.activationPolicy == .regular {
                g.hasWindow = true
            }

            if !isMain {
                g.children.append(ChildProcess(id: p.pid,
                                                name: String((p.path as NSString).lastPathComponent),
                                                memory: p.memory))
            }
            groups[root] = g
        }

        var windowed: [AppProcess] = []
        var background: [AppProcess] = []

        for (root, g) in groups {
            // 只保留真正在运行的 App（至少有一个主进程），避免把残留的扩展进程列出来
            guard g.hasMainProcess else { continue }
            // 自身也列出来，但强制归到「有窗口的程序」并禁止关闭
            let selfRoot = Bundle.main.bundleURL.standardizedFileURL.path + "/"
            let isSelf = root == selfRoot || (!Bundle.main.bundleIdentifier.isNilOrEmpty && g.bundleID == Bundle.main.bundleIdentifier)

            let children = g.children.sorted { $0.memory > $1.memory }
            let app = AppProcess(id: root,
                                 name: g.name.isEmpty ? (root as NSString).lastPathComponent : g.name,
                                 bundleID: g.bundleID,
                                 icon: iconCache[root],
                                 hasWindow: g.hasWindow,
                                 totalMemory: g.totalMemory,
                                 mainPID: g.mainPID,
                                 children: children,
                                 isSelf: isSelf)
            // 无窗口的 com.apple.* 系统代理一律不显示（它们不是用户 App）
            if !g.hasWindow && g.bundleID.hasPrefix("com.apple.") { continue }
            if g.hasWindow { windowed.append(app) } else { background.append(app) }
        }

        windowed.sort { $0.totalMemory > $1.totalMemory }
        background.sort { $0.totalMemory > $1.totalMemory }
        return (windowed, background)
    }

    /// 关闭整个 App：先尝试正常退出主进程，再清理残留子进程。
    @discardableResult
    static func quit(_ app: AppProcess) -> Bool {
        if let main = NSRunningApplication(processIdentifier: app.mainPID),
           main.terminate() {
            return true
        }
        if !app.bundleID.isEmpty,
           let main = NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).first,
           main.terminate() {
            return true
        }
        // 兜底：SIGTERM 主进程 + 所有子进程
        var ok = false
        if app.mainPID > 0, kill(app.mainPID, SIGTERM) == 0 { ok = true }
        for child in app.children {
            if kill(child.id, SIGTERM) == 0 { ok = true }
        }
        return ok
    }

    /// 强制结束：给主进程和所有子进程发信号（SIGTERM / SIGKILL）
    static func forceTerminate(_ app: AppProcess, signal: Int32) {
        if app.mainPID > 0 { kill(app.mainPID, signal) }
        for child in app.children { kill(child.id, signal) }
    }

    /// 系统整体内存占用（活跃 + 有线 + 压缩）
    static func systemMemoryUsage() -> SystemMemoryUsage {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = ProcessInfo.processInfo.physicalMemory
        guard result == KERN_SUCCESS else {
            return SystemMemoryUsage(used: 0, total: total)
        }
        let pageSize = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count)
                    + UInt64(stats.wire_count)
                    + UInt64(stats.compressor_page_count)) * pageSize
        return SystemMemoryUsage(used: min(used, total), total: total)
    }

    // MARK: - 枚举

    private struct ProcInfo {
        let pid: pid_t
        let path: String
        let memory: UInt64
    }

    private static func allProcesses() -> [ProcInfo] {
        var pids = [pid_t](repeating: 0, count: 8192)
        let count = pids.withUnsafeMutableBufferPointer { buf -> Int in
            Int(nsb_list_pids(buf.baseAddress, Int32(buf.count)))
        }
        guard count > 0 else { return [] }

        var out: [ProcInfo] = []
        out.reserveCapacity(count)
        var pathBuf = [CChar](repeating: 0, count: 4096)
        for i in 0..<min(count, pids.count) {
            let pid = pids[i]
            guard pid > 0 else { continue }
            let len = pathBuf.withUnsafeMutableBufferPointer { buf -> Int32 in
                nsb_proc_path(pid, buf.baseAddress, Int32(buf.count))
            }
            guard len > 0 else { continue }
            let path = String(cString: pathBuf)
            out.append(ProcInfo(pid: pid, path: path, memory: nsb_proc_memory(pid)))
        }
        return out
    }

    /// 从任意进程路径中提取最外层 .app 根路径（带结尾斜杠）
    private static func appRoot(of path: String) -> String? {
        guard let r = path.range(of: ".app/") else {
            return path.hasSuffix(".app") ? path + "/" : nil
        }
        return String(path[path.startIndex..<r.upperBound])
    }

    /// 明确需要隐藏的后台系统组件（不是用户会主动使用的 App）。
    /// 注意：Safari、文本编辑、终端、活动监视器等系统自带 App 必须保留显示。
    private static let hiddenSystemBundles: Set<String> = [
        "com.apple.finder",                      // 访达常驻，关掉会导致桌面异常
        "com.apple.dock",
        "com.apple.controlcenter",
        "com.apple.systemuiserver",
        "com.apple.notificationcenterui",
        "com.apple.Spotlight",
        "com.apple.wallpaper.agent",
        "com.apple.AccessibilityUIServer",
        "com.apple.WindowManager",
        "com.apple.loginwindow",
        "com.apple.UserNotificationCenter",
        "com.apple.TextInputMenuAgent",
        "com.apple.wifi.WiFiAgent",
        "com.apple.Siri",
        "com.apple.storeuid",
        "com.apple.MobileDeviceUpdater",
        "com.apple.accessibility.universalAccessAuthWarn",
        "com.apple.PowerChime",
        "com.apple.AirPlayUIAgent",
        "com.apple.CoreServicesUIAgent",
        "com.apple.UIKitSystem",
        "com.apple.TextInputSwitcher",
        "com.apple.CoreLocationAgent",
        "com.apple.security.KeychainCircleNotification",
        "com.apple.EscrowSecurityAlert",
        "com.apple.universalcontrol",
        "com.apple.UniversalControl",
        "com.apple.controlcenter"
    ]

    /// 非 .app 的系统二进制所在路径，直接排除
    private static let hiddenPathPrefixes = [
        "/usr/", "/sbin/", "/bin/", "/private/var/", "/Library/Apple/"
    ]

    private static func isUserApp(_ root: String) -> Bool {
        for p in hiddenPathPrefixes where root.hasPrefix(p) { return false }

        let info = bundleInfo(root)

        // 明确的系统后台组件：隐藏
        if hiddenSystemBundles.contains(info.bundleID) { return false }

        // com.apple.* 的其它 App：
        // 只有位于标准应用目录（含 Safari 的 Cryptex 路径）才保留，其余视为后台组件
        if info.bundleID.hasPrefix("com.apple.") {
            let keepPrefixes = [
                "/System/Applications/",
                "/Applications/",
                "/System/Volumes/Preboot/Cryptexes/App/System/Applications/",
                "/System/Library/CoreServices/"
            ]
            return keepPrefixes.contains { root.hasPrefix($0) }
        }

        return true
    }

    private static var infoCache: [String: (name: String, bundleID: String)] = [:]

    private static let infoLock = NSLock()

    private static func bundleInfo(_ root: String) -> (name: String, bundleID: String) {
        infoLock.lock()
        defer { infoLock.unlock() }
        if let cached = infoCache[root] { return cached }
        let url = URL(fileURLWithPath: root)
        let dict = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist")) as? [String: Any]
        var name = (dict?["CFBundleDisplayName"] as? String)
            ?? (dict?["CFBundleName"] as? String)
            ?? ((root as NSString).lastPathComponent.replacingOccurrences(of: ".app/", with: ""))
        name = name.trimmingCharacters(in: .whitespaces)
        if name.isEmpty {
            name = (root as NSString).lastPathComponent.replacingOccurrences(of: ".app/", with: "")
        }
        let bundleID = (dict?["CFBundleIdentifier"] as? String) ?? ""
        let info = (name, bundleID)
        infoCache[root] = info
        return info
    }
}

struct SystemMemoryUsage {
    let used: UInt64
    let total: UInt64
    var percent: Double { total > 0 ? Double(used) / Double(total) * 100 : 0 }
}

enum MemoryFormatter {
    static func string(_ bytes: UInt64) -> String {
        if bytes == 0 { return "—" }
        let mb = Double(bytes) / 1024 / 1024
        if mb >= 1024 {
            return String(format: "%.2f GB", mb / 1024)
        }
        if mb >= 100 {
            return String(format: "%.0f MB", mb)
        }
        return String(format: "%.1f MB", mb)
    }
}

private extension Optional where Wrapped == String {
    var isNilOrEmpty: Bool { self?.isEmpty ?? true }
}
