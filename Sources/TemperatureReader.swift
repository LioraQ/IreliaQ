import Foundation

struct TempSensor {
    let key: String
    let celsius: Double
    let label: String
}

/// 通过 SMC 读取 Apple Silicon 的温度传感器。
/// 读取 AppleSMC 需要 root，所以调用安装好的免密小工具（sudoers 里只放开这一条）。
final class TemperatureReader {
    static let shared = TemperatureReader()

    private let toolPath = "/usr/local/libexec/nsbtemp"
    private var cached: [TempSensor] = []
    private var lastRead: TimeInterval = -1

    /// 缓存 2 秒，避免频繁起进程
    func sensors(maxAge: TimeInterval = 2) -> [TempSensor] {
        let now = Date().timeIntervalSince1970
        if now - lastRead < maxAge { return cached }
        lastRead = now
        cached = Self.parse(runTool())
        return cached
    }

    /// 最接近手掌摸到的机身温度：优先电池温度（贴在底壳内侧），其次 CPU 平均
    var bodyTemperature: Double? {
        let list = sensors()
        if let t = list.first(where: { $0.key == "TB0T" })?.celsius, t > 0 { return t }
        if let t = list.first(where: { $0.key.hasPrefix("TB") })?.celsius, t > 0 { return t }
        let cpu = list.filter { $0.key.hasPrefix("Tc") }
        guard !cpu.isEmpty else { return nil }
        return cpu.map { $0.celsius }.reduce(0, +) / Double(cpu.count)
    }

    private func runTool() -> String {
        guard FileManager.default.isExecutableFile(atPath: toolPath) else { return "" }
        // 读取器已设为 setuid root，直接执行即可，不需要 sudo，也不会弹密码框
        if let output = Self.exec("/usr/local/libexec/nsbtemp", []), !output.isEmpty {
            return output
        }
        return Self.exec("/usr/bin/sudo", ["-n", toolPath]) ?? ""
    }

    private static func exec(_ path: String, _ args: [String]) -> String? {
        guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return nil
        }
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func parse(_ text: String) -> [TempSensor] {
        text.split(separator: "\n").compactMap { line -> TempSensor? in
            let parts = line.split(separator: "\t")
            guard parts.count >= 3, let value = Double(parts[1]) else { return nil }
            // 0 表示该键存在但读不到有效值，过滤掉
            guard value > 0, value < 150 else { return nil }
            return TempSensor(key: String(parts[0]), celsius: value, label: String(parts[2]))
        }
    }
}
