import Foundation
import Darwin
import IOKit

/// 系统级指标：CPU 占用、GPU 占用、SoC 温度。
/// 只在打开面板时采样一次，不做后台轮询。
enum SystemStats {
    struct Snapshot {
        var cpuPercent: Double = 0
        var gpuPercent: Double = 0
        var temperature: Double? = nil
    }

    private static var lastCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?

    // MARK: - CPU

    static func cpuUsage() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let user = UInt64(info.cpu_ticks.0)
        let system = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)

        defer { lastCPUTicks = (user, system, idle, nice) }

        guard let last = lastCPUTicks else { return 0 }
        let dUser = Double(user &- last.user)
        let dSystem = Double(system &- last.system)
        let dIdle = Double(idle &- last.idle)
        let dNice = Double(nice &- last.nice)
        let total = dUser + dSystem + dIdle + dNice
        guard total > 0 else { return 0 }
        return min(100, max(0, (dUser + dSystem + dNice) / total * 100))
    }

    // MARK: - GPU

    static func gpuUsage() -> Double {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                           IOServiceMatching("IOAccelerator"),
                                           &iterator) == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(iterator) }

        var best: Double = 0
        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            if let props = IORegistryEntryCreateCFProperty(entry,
                                                           "PerformanceStatistics" as CFString,
                                                           kCFAllocatorDefault,
                                                           0)?.takeRetainedValue() as? [String: Any],
               let util = props["Device Utilization %"] as? Double {
                best = max(best, util)
            } else if let props = IORegistryEntryCreateCFProperty(entry,
                                                                  "PerformanceStatistics" as CFString,
                                                                  kCFAllocatorDefault,
                                                                  0)?.takeRetainedValue() as? [String: Any],
                      let util = props["Device Utilization %"] as? Int {
                best = max(best, Double(util))
            }
            IOObjectRelease(entry)
            entry = IOIteratorNext(iterator)
        }
        return min(100, max(0, best))
    }

    // MARK: - 温度（Apple Silicon PMU 传感器，私有接口，读不到就返回 nil）

    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef?, CFDictionary?) -> Void
    private typealias CopyServicesFn = @convention(c) (CFTypeRef?) -> Unmanaged<CFArray>?
    private typealias CopyPropertyFn = @convention(c) (CFTypeRef?, CFString?) -> Unmanaged<CFTypeRef>?

    private static let hid: (create: CreateClientFn, setMatching: SetMatchingFn, services: CopyServicesFn, property: CopyPropertyFn)? = {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else { return nil }
        guard let c = dlsym(handle, "IOHIDEventSystemClientCreateSimpleClient"),
              let m = dlsym(handle, "IOHIDEventSystemClientSetMatching"),
              let s = dlsym(handle, "IOHIDEventSystemClientCopyServices"),
              let p = dlsym(handle, "IOHIDServiceClientCopyProperty") else { return nil }
        return (unsafeBitCast(c, to: CreateClientFn.self),
                unsafeBitCast(m, to: SetMatchingFn.self),
                unsafeBitCast(s, to: CopyServicesFn.self),
                unsafeBitCast(p, to: CopyPropertyFn.self))
    }()

    static func temperature() -> Double? {
        // 优先用 SMC（Apple Silicon 上唯一可靠来源），读不到再退回 IOHID
        if let t = TemperatureReader.shared.bodyTemperature { return t }
        guard let hid else { return nil }
        guard let clientRef = hid.create(kCFAllocatorDefault) else { return nil }
        let client = clientRef.takeRetainedValue()
        let matching: [String: Any] = ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5]
        hid.setMatching(client, matching as CFDictionary)
        guard let servicesRef = hid.services(client) else { return nil }
        let services = servicesRef.takeRetainedValue() as NSArray

        var readings: [Double] = []
        for case let service as CFTypeRef in services {
            let name = (hid.property(service, "Product" as CFString)?.takeRetainedValue() as? String) ?? ""
            let lower = name.lowercased()
            guard lower.contains("tdie") || lower.contains("die") || lower.contains("soc") else { continue }
            if let v = hid.property(service, "Temperature" as CFString)?.takeRetainedValue() as? Double,
               v > 0, v < 150 {
                readings.append(v)
            }
        }
        guard !readings.isEmpty else { return nil }
        return readings.reduce(0, +) / Double(readings.count)
    }

    static func sample() -> Snapshot {
        Snapshot(cpuPercent: cpuUsage(), gpuPercent: gpuUsage(), temperature: temperature())
    }
}
