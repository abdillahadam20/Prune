/// Deletes for good, through Docker's own command. Call it only from the Plan, after the user confirmed.
public enum DockerCleaner {
    public static func clean(_ part: DockerPart) -> ActionOutcome {
        guard let tool = DockerTool.onThisMac() else { return .skipped(.dockerClosed) }
        return clean(part, tool)
    }

    static func clean(_ part: DockerPart, _ tool: DockerTool) -> ActionOutcome {
        guard let before = DockerScanner.usage(tool) else { return .skipped(.dockerClosed) }
        switch part {
        case .buildCache:
            guard before.buildCache > 0 else { return .skipped(.inUseOrEmpty) }
            // Docker itself keeps what a running build uses.
            _ = tool.run(["builder", "prune", "--all", "--force"], 600)
        case .images:
            guard !before.images.isEmpty else { return .skipped(.inUseOrEmpty) }
            // Not `image prune`, which also takes images fetched by digest. Never --force: Docker refuses what a container uses.
            var ids = before.images.map(\.id)[...]
            while !ids.isEmpty {
                _ = tool.run(["image", "rm"] + ids.prefix(100), 600)
                ids = ids.dropFirst(100)
            }
        }
        // Measured, because Docker may keep a part of it.
        guard let after = DockerScanner.usage(tool) else { return .failed(.dockerRefused) }
        let size = { (usage: DockerScanner.Usage) in part == .buildCache ? usage.buildCache : usage.images.reduce(0) { $0 + $1.bytes } }
        let freed = size(before) - size(after)
        return freed > 0 ? .done(freed: freed, note: .insideDocker) : .failed(.dockerRefused)
    }
}
