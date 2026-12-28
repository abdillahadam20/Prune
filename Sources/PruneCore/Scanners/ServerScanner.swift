import Darwin
import Foundation

/// Which programs wait for visitors on a port. Only reads, and only programs of this user.
public enum ServerScanner {
    /// They open ports for themselves, not for someone to visit.
    private static let notServers: Set<String> = ["claude", "adb"]

    static func scan(_ processes: [RunningProcess], in folders: [String]) -> [RunningServer] {
        processes.filter { process in folders.contains { isInside(process.folder, $0) } }
            .compactMap { server(pid: $0.pid) }
            .sorted { ($0.ports[0], $0.pid) < ($1.ports[0], $1.pid) }
    }

    /// Nil when it is gone or serves nothing.
    static func server(pid: pid_t) -> RunningServer? {
        guard pid > 0, let process = ProcessScanner.process(pid), !notServers.contains(process.name), let startedAt = startDate(of: pid) else { return nil }
        let ports = ports(of: pid)
        guard !ports.isEmpty else { return nil }
        return RunningServer(pid: pid, name: process.name, folder: process.folder, ports: ports, startedAt: startedAt, memory: AppScanner.memory(of: pid),
                             kind: ServerKind.name(of: pid), starter: starter(of: pid))
    }

    /// Those in the given folder. A worktree can sit inside another one, and then the inner one has it.
    static func servers(in folder: String, among servers: [RunningServer], folders: [String]) -> [RunningServer] {
        servers.filter { server in folders.filter { isInside(server.folder, $0) }.max { $0.count < $1.count } == folder }
    }

    private static func isInside(_ path: String, _ folder: String) -> Bool { path == folder || path.hasPrefix(folder + "/") }

    /// macOS hands out ports from here on by itself. Nobody picked them, so nobody visits them.
    private static let firstTemporary = 49152

    private static func ports(of pid: pid_t) -> [Int] {
        let stride = MemoryLayout<proc_fdinfo>.stride
        let needed = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard needed > 0 else { return [] }
        var files = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(needed) / stride + 16)
        let filled = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &files, Int32(files.count * stride))
        var ports: Set<Int> = []
        for file in files.prefix(max(Int(filled), 0) / stride) where file.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
            var info = socket_fdinfo()
            let size = Int32(MemoryLayout<socket_fdinfo>.size)
            guard proc_pidfdinfo(pid, file.proc_fd, PROC_PIDFDSOCKETINFO, &info, size) == size, info.psi.soi_kind == Int32(SOCKINFO_TCP) else { continue }
            let tcp = info.psi.soi_proto.pri_tcp
            guard tcp.tcpsi_state == Int32(TSI_S_LISTEN) else { continue }
            let port = Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: tcp.tcpsi_ini.insi_lport)))
            if port > 0, port < firstTemporary { ports.insert(port) }
        }
        return ports.sorted()
    }

    /// Goes up from the program to whoever started it. Claude runs its commands in a shell too, so it wins.
    private static func starter(of pid: pid_t) -> RunningServer.Starter? {
        var pid = pid, hasShell = false
        for _ in 0..<20 {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout<proc_bsdinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_ppid > 1 else { break }
            pid = pid_t(info.pbi_ppid)
            let name = ProcessScanner.name(of: pid)
            if name == "claude" { return .claude }
            if ProcessScanner.isShell(name) { hasShell = true }
        }
        return hasShell ? .terminal : nil
    }

    private static func startDate(of pid: pid_t) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_uid == getuid() else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1e6)
    }
}
