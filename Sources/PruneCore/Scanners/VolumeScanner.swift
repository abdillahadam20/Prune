import DiskArbitration
import Foundation

/// The disks that stay in or on the Mac.
public enum VolumeScanner {
    /// What macOS says about a mounted volume.
    struct Facts {
        /// The disk macOS runs from. Always shown, also in a virtual machine, where it looks like a disk image.
        var isStartup = false
        var isLocal = true
        /// False for the parts macOS keeps to itself, such as Preboot and VM.
        var isBrowsable = true
        var isInternal = false
        /// A stick or a memory card. An external disk is not.
        var isRemovable = false
        /// How it is connected, such as "USB"; a disk image says "Virtual Interface".
        var connection: String?
        var total: Int64 = 0

        /// Anything macOS says nothing about is left out: it may be a disk image or a network drive.
        var isShown: Bool {
            if isStartup { return total > 0 }
            guard isLocal, isBrowsable, total > 0, let connection, connection != "Virtual Interface" else { return false }
            return isInternal || !isRemovable
        }
    }

    /// The startup disk first, then by name.
    public static func scan() -> [Volume] {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeIsLocalKey, .volumeIsBrowsableKey, .volumeIsInternalKey,
                                         .volumeIsRootFileSystemKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        guard let session = DASessionCreate(nil) else { return [] }
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: .skipHiddenVolumes) ?? []
        return urls.compactMap { url -> Volume? in
            guard let values = try? url.resourceValues(forKeys: keys), let free = values.volumeAvailableCapacity else { return nil }
            let disk = DADiskCreateFromVolumePath(nil, session, url as CFURL).flatMap(DADiskCopyDescription) as? [String: Any]
            let isStartup = values.volumeIsRootFileSystem ?? false
            let facts = Facts(isStartup: isStartup, isLocal: values.volumeIsLocal ?? false, isBrowsable: values.volumeIsBrowsable ?? false,
                              isInternal: values.volumeIsInternal ?? false,
                              isRemovable: disk?[kDADiskDescriptionMediaRemovableKey as String] as? Bool ?? true,
                              connection: disk?[kDADiskDescriptionDeviceProtocolKey as String] as? String,
                              total: Int64(values.volumeTotalCapacity ?? 0))
            guard facts.isShown else { return nil }
            return Volume(url: url, name: values.volumeName ?? url.lastPathComponent, isStartup: isStartup,
                          free: Int64(free), total: facts.total)
        }
        .sorted { $0.isStartup != $1.isStartup ? $0.isStartup : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
