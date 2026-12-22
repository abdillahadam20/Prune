import AppKit
import Darwin

public enum AppScanner {
    struct Node: Equatable {
        var pid: pid_t
        var parent: pid_t
        /// The app macOS holds accountable; helpers started through launchd have no other link to it.
        var responsible: pid_t
        var name: String
        var memory: Int64
    }

    /// Finder is part of macOS and Prune cannot quit itself.
    static func isOffLimits(pid: pid_t, bundleID: String?) -> Bool {
        pid == getpid() || bundleID == "com.apple.finder"
    }

    public static func openApps() -> [OpenApp] {
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated
        }
        let loads = loads(of: Set(running.map(\.processIdentifier)), among: nodes())
        return running.compactMap { app in
            let pid = app.processIdentifier
            guard !isOffLimits(pid: pid, bundleID: app.bundleIdentifier), let load = loads[pid] else { return nil }
            return OpenApp(pid: pid, bundleID: app.bundleIdentifier, name: name(of: app),
                           launchedAt: app.launchDate, memory: load.memory, program: load.program)
        }
        .sorted { $0.memory > $1.memory }
    }

    static func name(of app: NSRunningApplication) -> String {
        // The Android emulator is a bare program without a readable name of its own.
        if app.executableURL?.path.contains("/emulator/qemu/") == true { return "Android Emulator" }
        // Some names carry invisible text-direction marks.
        let name = (app.localizedName ?? "").trimmingCharacters(in: .controlCharacters.union(.whitespaces))
        return name.isEmpty ? "App tanpa nama" : name
    }

    /// Gives every process to the nearest app above it, or else to the app responsible for it.
    static func loads(of apps: Set<pid_t>, among nodes: [Node]) -> [pid_t: (memory: Int64, program: String?)] {
        let byPID = Dictionary(nodes.map { ($0.pid, $0) }) { first, _ in first }
        func owner(of node: Node) -> pid_t? {
            var current = node, steps = 0
            while steps < 64 {
                if apps.contains(current.pid) { return current.pid }
                guard let parent = byPID[current.parent] else { break }
                current = parent
                steps += 1
            }
            return apps.contains(node.responsible) ? node.responsible : nil
        }
        var result: [pid_t: (memory: Int64, program: String?)] = [:]
        for node in nodes {
            guard let owner = owner(of: node) else { continue }
            var load = result[owner] ?? (0, nil)
            load.memory += node.memory
            let inShell = byPID[node.parent].map { ProcessScanner.isShell($0.name) } ?? false
            let isProgram = node.name == "claude" || inShell && !ProcessScanner.isShell(node.name) && !promptHelpers.contains(node.name)
            if node.pid != owner, isProgram, load.program != "claude" { load.program = node.name }
            result[owner] = load
        }
        return result
    }

    /// Started by shell prompts, not by the user.
    private static let promptHelpers: Set<String> = ["gitstatusd", "gitstatusd-darwin-arm64", "gitstatusd-darwin-x86_64"]

    static func nodes() -> [Node] {
        ProcessScanner.pids().compactMap { pid in
            var info = proc_bsdshortinfo()
            let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size else { return nil }
            return Node(pid: pid, parent: pid_t(info.pbsi_ppid), responsible: responsible(pid) ?? pid,
                        name: ProcessScanner.name(of: pid), memory: footprint(of: pid))
        }
    }

    private static func footprint(of pid: pid_t) -> Int64 {
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? Int64(usage.ri_phys_footprint) : 0
    }

    /// Not in Apple's public headers, so it is looked up at run time; without it only parents count.
    private static let responsible: @Sendable (pid_t) -> pid_t? = {
        typealias Lookup = @convention(c) (pid_t) -> pid_t
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else {
            return { _ in nil }
        }
        let lookup = unsafeBitCast(symbol, to: Lookup.self)
        return { pid in
            let owner = lookup(pid)
            return owner > 0 ? owner : nil
        }
    }()
}
