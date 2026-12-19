import Foundation

/// 每进程网速采样器。
/// 使用系统自带 `nettop` 读取每个进程的累计收发字节，两次采样做差得到实时速度。
/// 仅在程序面板打开且用户开启「显示每个程序的网速」时才运行，关闭面板即停止。
final class PerAppNetworkMonitor {
    typealias Speeds = [pid_t: (down: Double, up: Double)]

    var onUpdate: ((Speeds) -> Void)?

    private var lastSample: [pid_t: (inBytes: UInt64, outBytes: UInt64, time: TimeInterval)] = [:]
    private var timer: Timer?
    private var isSampling = false

    func start() {
        guard timer == nil else { return }
        lastSample.removeAll()
        sample()
        let t = Timer(timeInterval: 1.0, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        lastSample.removeAll()
    }

    @objc private func tick() { sample() }

    private func sample() {
        guard !isSampling else { return }
        isSampling = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            let raw = Self.runNettop()
            let now = Date().timeIntervalSince1970

            var speeds: Speeds = [:]
            for item in raw {
                if let last = self.lastSample[item.pid] {
                    let dt = now - last.time
                    if dt > 0.05 {
                        let dIn = item.inBytes >= last.inBytes ? item.inBytes - last.inBytes : 0
                        let dOut = item.outBytes >= last.outBytes ? item.outBytes - last.outBytes : 0
                        speeds[item.pid] = (Double(dIn) / dt, Double(dOut) / dt)
                    }
                }
                self.lastSample[item.pid] = (item.inBytes, item.outBytes, now)
            }

            DispatchQueue.main.async {
                self.isSampling = false
                self.onUpdate?(speeds)
            }
        }
    }

    private struct RawItem {
        let pid: pid_t
        let inBytes: UInt64
        let outBytes: UInt64
    }

    private static func runNettop() -> [RawItem] {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        task.arguments = ["-P", "-L", "1", "-x", "-J", "bytes_in,bytes_out"]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return [] }

        var items: [RawItem] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.count >= 3 else { continue }
            let namePID = String(parts[0])
            guard let dot = namePID.lastIndex(of: ".") else { continue }
            let pidStr = namePID[namePID.index(after: dot)...]
            guard let pid = pid_t(pidStr),
                  let inB = UInt64(parts[1]),
                  let outB = UInt64(parts[2]) else { continue }
            items.append(RawItem(pid: pid, inBytes: inB, outBytes: outB))
        }
        return items
    }
}

enum CompactSpeedFormatter {
    /// 数值部分（不含箭头）
    static func value(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond < 1024 {
            return "0"
        } else if bytesPerSecond < 1024 * 1024 {
            return String(format: "%.0fK", bytesPerSecond / 1024)
        } else if bytesPerSecond < 1024 * 1024 * 1024 {
            let mb = bytesPerSecond / 1024 / 1024
            return mb >= 100 ? String(format: "%.0fM", mb) : String(format: "%.1fM", mb)
        } else {
            return String(format: "%.1fG", bytesPerSecond / 1024 / 1024 / 1024)
        }
    }
}
