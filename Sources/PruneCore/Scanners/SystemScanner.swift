import Darwin
import Foundation

public enum SystemScanner {
    /// Nil when macOS refuses any of the readings, so the UI never shows a made-up zero.
    public static func usage() -> SystemUsage? {
        guard let memoryUsed = memoryUsed(), let swap = swap(),
              let disk = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()),
              let free = (disk[.systemFreeSize] as? NSNumber)?.int64Value,
              let total = (disk[.systemSize] as? NSNumber)?.int64Value
        else { return nil }
        return SystemUsage(memoryUsed: memoryUsed, memoryTotal: Int64(ProcessInfo.processInfo.physicalMemory),
                           swapUsed: Int64(swap.xsu_used), swapTotal: Int64(swap.xsu_total),
                           diskFree: free, diskTotal: total)
    }

    /// Same sum as "Memory Used" in Activity Monitor: app memory + wired + compressed.
    private static func memoryUsed() -> Int64? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let app = Int64(stats.internal_page_count) - Int64(stats.purgeable_count)
        return (app + Int64(stats.wire_count) + Int64(stats.compressor_page_count)) * Int64(getpagesize())
    }

    public static func cpuTicks() -> CPUTicks? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var load = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        // In the order of CPU_STATE_USER, SYSTEM, IDLE and NICE.
        let ticks = load.cpu_ticks
        return CPUTicks(busy: ticks.0 &+ ticks.1 &+ ticks.3, idle: ticks.2)
    }

    private static func swap() -> xsw_usage? {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        return sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 ? usage : nil
    }
}
