import Foundation
import Darwin

/// 读取系统网络接口累计收发字节数
struct NetSpeedSampler {
    private var lastIn: UInt64 = 0
    private var lastOut: UInt64 = 0
    private var lastTime: TimeInterval = 0
    private var initialized = false

    /// 返回 (下载字节/秒, 上传字节/秒)
    mutating func sample() -> (down: Double, up: Double) {
        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0

        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>? = nil
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return (0, 0)
        }
        defer { freeifaddrs(ifaddrPtr) }

        var ptr = first
        while true {
            let ifa = ptr.pointee
            if ifa.ifa_addr?.pointee.sa_family == UInt8(AF_LINK) {
                let name = String(cString: ifa.ifa_name)
                // 跳过回环、以及非物理/虚拟接口：lo, awdl, llw, utun, bridge 等
                let skip = name.hasPrefix("lo") || name.hasPrefix("awdl")
                    || name.hasPrefix("llw") || name.hasPrefix("utun")
                    || name.hasPrefix("bridge") || name.hasPrefix("gif")
                    || name.hasPrefix("stf") || name.hasPrefix("en5")
                if !skip, let data = ifa.ifa_data {
                    let networkData = data.assumingMemoryBound(to: if_data.self).pointee
                    totalIn &+= UInt64(networkData.ifi_ibytes)
                    totalOut &+= UInt64(networkData.ifi_obytes)
                }
            }
            guard let next = ifa.ifa_next else { break }
            ptr = next
        }

        let now = Date().timeIntervalSince1970
        defer {
            lastIn = totalIn
            lastOut = totalOut
            lastTime = now
        }

        guard initialized, lastTime > 0 else {
            initialized = true
            return (0, 0)
        }

        let elapsed = now - lastTime
        guard elapsed > 0 else { return (0, 0) }

        let downDelta = totalIn >= lastIn ? totalIn - lastIn : 0
        let upDelta = totalOut >= lastOut ? totalOut - lastOut : 0
        return (Double(downDelta) / elapsed, Double(upDelta) / elapsed)
    }
}

enum SpeedFormatter {
    /// 全局统一：只显示 K / M / G，不带 B
    static func string(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond < 1 { return "0" }
        let kb = bytesPerSecond / 1024
        if kb < 1024 {
            return String(format: "%.0f K", kb)
        }
        let mb = kb / 1024
        if mb < 1024 {
            return String(format: "%.1f M", mb)
        }
        let gb = mb / 1024
        return String(format: "%.2f G", gb)
    }

    /// 状态栏用的紧凑写法：兆档只留整数（2M / 12M），千档 181K，宽度最小化
    static func compact(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond < 1 { return "0" }
        let kb = bytesPerSecond / 1024
        if kb < 1024 { return String(format: "%.0fK", kb) }
        let mb = kb / 1024
        if mb < 10 { return String(format: "%.1fM", mb) }
        if mb < 1024 { return String(format: "%.0fM", mb) }
        let gb = mb / 1024
        return String(format: "%.1fG", gb)
    }
}
