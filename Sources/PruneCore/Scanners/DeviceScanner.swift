import Darwin
import Foundation
import IOKit

public enum DeviceScanner {
    public static func scan() -> DeviceInfo {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return DeviceInfo(model: productName() ?? text("hw.model"), chip: text("machdep.cpu.brand_string"),
                          memory: Int64(ProcessInfo.processInfo.physicalMemory),
                          system: "macOS \(version.majorVersion).\(version.minorVersion)" + (version.patchVersion > 0 ? ".\(version.patchVersion)" : ""))
    }

    /// Only Macs with Apple silicon carry their full name.
    private static func productName() -> String? {
        let entry = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        guard entry != 0 else { return nil }
        defer { IOObjectRelease(entry) }
        let value = IORegistryEntryCreateCFProperty(entry, "product-name" as CFString, nil, 0)?.takeRetainedValue()
        return (value as? Data).flatMap(name(from:))
    }

    /// The registry keeps texts with a zero at the end.
    static func name(from data: Data) -> String? {
        let text = String(decoding: data.prefix { $0 != 0 }, as: UTF8.self).trimmed
        return text.isEmpty ? nil : text
    }

    private static func text(_ key: String) -> String? {
        var size = 0
        guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var data = Data(count: size)
        guard data.withUnsafeMutableBytes({ sysctlbyname(key, $0.baseAddress, &size, nil, 0) }) == 0 else { return nil }
        return name(from: data)
    }

    /// Nil when the disk does not say, which is common for disks on USB. Never a guess.
    public static func health(of volume: URL) -> DiskHealth? {
        guard let result = try? Shell.execute("/usr/sbin/diskutil", ["info", "-plist", volume.path], timeout: 10), result.status == 0 else { return nil }
        return health(diskutil: Data(result.stdout.utf8))
    }

    static func health(diskutil: Data) -> DiskHealth? {
        let info = try? PropertyListSerialization.propertyList(from: diskutil, format: nil) as? [String: Any]
        return switch info?["SMARTStatus"] as? String {
        case "Verified": .good
        case "Failing": .failing
        default: nil
        }
    }
}
