import Darwin
import Foundation

public struct RunningProcess: Equatable, Sendable {
    public var name: String
    public var folder: String
}

/// Which programs are working inside which folder.
public enum ProcessScanner {
    public static func all() -> [RunningProcess] {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard count > 0 else { return [] }
        return pids.prefix(Int(count)).filter { $0 > 0 && $0 != getpid() }.compactMap { pid in
            var info = proc_vnodepathinfo()
            let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
            let folder = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { text($0) }
            guard !folder.isEmpty, folder != "/" else { return nil }
            return RunningProcess(name: name(of: pid), folder: folder)
        }
    }

    /// The most telling program inside `folder`: Claude first, a bare shell last.
    public static func main(in folder: String, among processes: [RunningProcess]) -> String? {
        let shells: Set<String> = ["zsh", "bash", "fish", "sh", "login"]
        let inside = processes.filter { $0.folder == folder || $0.folder.hasPrefix(folder + "/") }.map(\.name)
        return inside.first { $0 == "claude" } ?? inside.first { !shells.contains($0) } ?? inside.first
    }

    private static func name(of pid: pid_t) -> String {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        let full = String(decoding: path.prefix(Int(max(length, 0))), as: UTF8.self)
        // Claude Code's binary is named after its version, so go by where it is installed.
        if full.contains("/claude/") || full.hasSuffix("/claude") { return "claude" }
        return full.isEmpty ? "proses" : URL(fileURLWithPath: full).lastPathComponent
    }

    private static func text(_ bytes: UnsafeRawBufferPointer) -> String {
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
