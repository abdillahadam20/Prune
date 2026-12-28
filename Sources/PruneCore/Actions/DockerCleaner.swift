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

    /// One thing the user picked by name.
    public static func delete(_ thing: DockerThing) -> ActionOutcome {
        guard let tool = DockerTool.onThisMac() else { return .skipped(.dockerClosed) }
        return delete(thing, tool)
    }

    static func delete(_ thing: DockerThing, _ tool: DockerTool) -> ActionOutcome {
        guard let before = DockerScanner.contents(tool) else { return .skipped(.dockerClosed) }
        // Also when only its size is another: then something wrote in it.
        guard before.entries(thing.kind).contains(where: { $0.thing == thing }) else { return .skipped(.changedSinceScan) }
        // Never --force, and no --volumes: Docker refuses what is in use, and a container's volumes stay.
        switch thing.kind {
        case .container: _ = tool.run(["container", "rm", thing.id], 600)
        case .volume: _ = tool.run(["volume", "rm", thing.id], 600)
        case .image: _ = tool.run(["image", "rm", thing.id], 600)
        }
        guard let after = DockerScanner.contents(tool), !after.entries(thing.kind).contains(where: { $0.thing?.id == thing.id }) else { return .failed(.dockerRefused) }
        let isShared = thing.imageID != nil && after.images.contains { $0.imageID == thing.imageID }
        return .done(freed: isShared ? 0 : thing.bytes ?? 0, note: .insideDocker)
    }
}
