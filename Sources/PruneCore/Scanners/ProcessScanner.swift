import Darwin
import Foundation

public struct RunningProcess: Equatable, Sendable {
    public var name: String
    public var folder: String
    var pid: pid_t = 0
    /// A small tool of macOS, often gone a moment later. It says little about who works here.
    var isHelper = false
}

/// Which programs are working inside which folder.
public enum ProcessScanner {
    public static func all() -> [RunningProcess] {
        pids().filter { $0 != getpid() }.compactMap(process)
    }

    static func process(_ pid: pid_t) -> RunningProcess? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let folder = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { text($0) }
        guard !folder.isEmpty, folder != "/" else { return nil }
        let name = name(of: pid), path = path(of: pid) ?? ""
        let isHelper = !isShell(name) && ["/bin/", "/sbin/", "/usr/bin/", "/usr/sbin/", "/usr/libexec/"].contains(where: path.hasPrefix)
        return RunningProcess(name: name, folder: folder, pid: pid, isHelper: isHelper)
    }

    static func pids() -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return pids.prefix(Int(max(count, 0))).filter { $0 > 0 }
    }

    static func isShell(_ name: String) -> Bool { ["zsh", "bash", "fish", "sh", "login"].contains(name) }

    /// The most telling program inside `folder`: Claude first, then what is neither a shell nor a tool of macOS.
    public static func main(in folder: String, among processes: [RunningProcess]) -> String? {
        let inside = processes.filter { $0.folder == folder || $0.folder.hasPrefix(folder + "/") }
        let telling = inside.first { $0.name == "claude" } ?? inside.first { !isShell($0.name) && !$0.isHelper }
        return (telling ?? inside.first { isShell($0.name) } ?? inside.first)?.name
    }

    /// Every program inside `folder`, without shells when something else runs too.
    static func programs(in folder: String, among processes: [RunningProcess]) -> [String] {
        let inside = processes.filter { $0.folder == folder || $0.folder.hasPrefix(folder + "/") }
        let telling = inside.filter { !isShell($0.name) && !$0.isHelper }
        return Set((telling.isEmpty ? inside : telling).map(\.name)).sorted()
    }

    static func path(of pid: pid_t) -> String? {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        return length > 0 ? String(decoding: path.prefix(Int(length)), as: UTF8.self) : nil
    }

    static func name(of pid: pid_t) -> String {
        guard let full = path(of: pid) else { return "?" }
        // Claude Code's binary is named after its version, so go by where it is installed.
        if full.contains("/claude/") || full.hasSuffix("/claude") { return "claude" }
        return URL(fileURLWithPath: full).lastPathComponent
    }

    private static func text(_ bytes: UnsafeRawBufferPointer) -> String {
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
