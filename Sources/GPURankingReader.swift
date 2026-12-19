import AppKit

/// 一条 GPU 占用记录（来自 nsbgpu / powermetrics 的每进程 GPU ms/s）
struct GPURow {
    let name: String
    let pid: Int
    let gpuMs: Double   // 每秒 GPU 毫秒
    var icon: NSImage? { NSRunningApplication(processIdentifier: pid_t(pid))?.icon }
}

/// 通过 setuid-root 的 nsbgpu 读取每进程 GPU 时间（与温度 nsbtemp 同模式，不弹密码）。
/// powermetrics 单次采样约 1 秒，故仅在 GPU 页按需调用，平时不跑。
enum GPURankingReader {
    static let toolPath = "/usr/local/libexec/nsbgpu"

    static var isAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: toolPath)
    }

    /// 采样一次，返回按 GPU ms/s 降序的每进程记录（仅 >0）。
    static func sample() -> [GPURow] {
        guard let out = runTool(), !out.isEmpty else { return [] }
        var rows: [GPURow] = []
        for line in out.split(separator: "\n") {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard parts.count >= 3,
                  let gpu = Double(parts[0]),
                  let pid = Int(parts[1]) else { continue }
            let name = parts[2...].joined(separator: "\t")
            if gpu > 0 { rows.append(GPURow(name: name, pid: pid, gpuMs: gpu)) }
        }
        rows.sort { $0.gpuMs > $1.gpuMs }
        return rows
    }

    private static func runTool() -> String? {
        guard FileManager.default.isExecutableFile(atPath: toolPath) else { return nil }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: toolPath)
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do { try proc.run() } catch { return nil }
        proc.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)
    }
}
