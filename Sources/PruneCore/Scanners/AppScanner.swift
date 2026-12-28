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
        var inMemory: Int64 = 0
        /// Tells a process from a later one with the same pid. 0 when macOS does not say.
        var startedAt: UInt64 = 0
    }

    /// An app with everything that counts towards it.
    struct Load {
        var nodes: [Node] = []
        var program: String?
        var memory: Int64 { nodes.reduce(0) { $0 + $1.memory } }
        var inMemory: Int64 { nodes.reduce(0) { $0 + $1.inMemory } }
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
                           launchedAt: app.launchDate, memory: load.memory, inMemory: load.inMemory, program: load.program)
        }
        .sorted { $0.memory > $1.memory }
    }

    static func name(of app: NSRunningApplication) -> String {
        // The Android emulator is a bare program without a readable name of its own.
        if app.executableURL?.path.contains("/emulator/qemu/") == true { return "Android Emulator" }
        // Some names carry invisible text-direction marks.
        let name = (app.localizedName ?? "").trimmingCharacters(in: .controlCharacters.union(.whitespaces))
        return name.isEmpty ? "?" : name
    }

    /// Gives every process to the nearest app above it, or else to the app responsible for it.
    static func loads(of apps: Set<pid_t>, among nodes: [Node]) -> [pid_t: Load] {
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
        var result: [pid_t: Load] = [:]
        for node in nodes {
            guard let owner = owner(of: node) else { continue }
            var load = result[owner] ?? Load()
            load.nodes.append(node)
            let inShell = byPID[node.parent].map { ProcessScanner.isShell($0.name) } ?? false
            let isProgram = node.name == "claude" || inShell && !ProcessScanner.isShell(node.name) && !promptHelpers.contains(node.name)
            if node.pid != owner, isProgram, load.program != "claude" { load.program = node.name }
            result[owner] = load
        }
        return result
    }

    /// The program that started all of these parts of an app. Nil when the app or macOS started one of them, because that one can still end by itself.
    static func program(using parts: Set<pid_t>, among nodes: [Node] = nodes(), path: (pid_t) -> String? = ProcessScanner.path(of:)) -> String? {
        let byPID = Dictionary(nodes.map { ($0.pid, $0) }) { first, _ in first }
        var program: String?
        for part in parts {
            var current = byPID[part], steps = 0
            while let node = current, steps < 64, parts.contains(node.pid) || ProcessScanner.isShell(node.name) {
                current = byPID[node.parent]
                steps += 1
            }
            guard let starter = current, starter.pid > 1, steps < 64 else { return nil }
            program = program ?? displayName(of: starter, path: path(starter.pid))
        }
        return program
    }

    private static func displayName(of node: Node, path: String?) -> String {
        if node.name == "claude" { return "Claude Code" }
        let bundle = path?.split(separator: "/").first { $0.hasSuffix(".app") }
        return bundle.map { String($0.dropLast(4)) } ?? node.name
    }

    /// Started by shell prompts, not by the user.
    private static let promptHelpers: Set<String> = ["gitstatusd", "gitstatusd-darwin-arm64", "gitstatusd-darwin-x86_64"]

    static func nodes() -> [Node] {
        ProcessScanner.pids().compactMap { pid in
            var info = proc_bsdshortinfo()
            let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size else { return nil }
            let usage = usage(of: pid)
            let memory = Int64(usage?.ri_phys_footprint ?? 0)
            return Node(pid: pid, parent: pid_t(info.pbsi_ppid), responsible: responsible(pid) ?? pid,
                        name: ProcessScanner.name(of: pid), memory: memory,
                        // Resident memory can hold files that other apps use too, and those stay.
                        inMemory: min(memory, Int64(usage?.ri_resident_size ?? 0)), startedAt: usage?.ri_proc_start_abstime ?? 0)
        }
    }

    static func memory(of pid: pid_t) -> Int64 {
        usage(of: pid).map { Int64(min($0.ri_phys_footprint, $0.ri_resident_size)) } ?? 0
    }

    static func isAlive(_ node: Node) -> Bool {
        if kill(node.pid, 0) == -1, errno == ESRCH { return false }
        return usage(of: node.pid)?.ri_proc_start_abstime ?? 0 == node.startedAt
    }

    private static func usage(of pid: pid_t) -> rusage_info_v4? {
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? usage : nil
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
