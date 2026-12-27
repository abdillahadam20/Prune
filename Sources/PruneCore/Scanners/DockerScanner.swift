import Foundation

/// The Docker on this Mac, reached only through its own command.
struct DockerTool: Sendable {
    /// What the command printed, or nil when it failed. The number is how many seconds it may take.
    let run: @Sendable ([String], Double) -> String?

    /// Nil when there is no Docker, or when its settings point to another computer.
    static func onThisMac() -> DockerTool? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let places = ["/usr/local/bin/docker", "/opt/homebrew/bin/docker", home + "/.docker/bin/docker", home + "/.orbstack/bin/docker",
                      "/Applications/Docker.app/Contents/Resources/bin/docker"]
        guard let program = places.first(where: FileManager.default.isExecutableFile),
              let answer = try? Shell.run(program, ["context", "inspect", "--format", "{{.Endpoints.docker.Host}}"], timeout: 10) else { return nil }
        let host = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isLocal(host) else { return nil }
        // Named outright, so nothing can switch to another server in between. A builder can be elsewhere too.
        let environment = ["DOCKER_HOST": host, "BUILDX_BUILDER": "default", "DOCKER_CLI_HINTS": "false"]
        return DockerTool { try? Shell.run(program, $0, environment: environment, timeout: $1) }
    }

    static func isLocal(_ host: String) -> Bool { host.hasPrefix("unix:///") && !host.contains("\n") }
}

public enum DockerScanner {
    /// Empty when Docker is not running. It is never started for this.
    public static func scan() -> [DockerItem] { DockerTool.onThisMac().map(scan) ?? [] }

    static func scan(_ tool: DockerTool) -> [DockerItem] {
        guard let usage = usage(tool) else { return [] }
        return [DockerItem(part: .buildCache, bytes: usage.buildCache), DockerItem(part: .images, bytes: usage.images.reduce(0) { $0 + $1.bytes })]
            .filter { $0.bytes > 0 }
    }

    struct Usage: Equatable {
        var buildCache: Int64
        var images: [Image]

        struct Image: Equatable {
            var id: String
            /// Without what it shares with other images.
            var bytes: Int64
        }
    }

    static func usage(_ tool: DockerTool) -> Usage? {
        let format = #"{"images":{{json .Images}},"builds":{{json .BuildCache}}}"#
        guard let text = tool.run(["system", "df", "--verbose", "--format", format], 30), var usage = read(text) else { return nil }
        guard !usage.images.isEmpty else { return usage }
        // An image fetched by its digest has no name in that list either, but someone asked for it.
        let names = tool.run(["image", "inspect", "--format", "{{.Id}} {{json .RepoTags}} {{json .RepoDigests}}"] + usage.images.map(\.id), 30) ?? ""
        let nameless = Set(names.split(separator: "\n").compactMap(namelessID))
        usage.images.removeAll { !nameless.contains($0.id) }
        return usage
    }

    private struct Answer: Decodable {
        var images: [Image]?
        var builds: [Build]?

        struct Image: Decodable { var ID, Repository, Tag, Containers, UniqueSize: String }
        struct Build: Decodable { var Size, InUse, Shared: String }
    }

    static func read(_ text: String) -> Usage? {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: Data(text.utf8)) else { return nil }
        let images = (answer.images ?? []).compactMap { image -> Usage.Image? in
            // Unknown is "N/A", and then it may be in use.
            guard image.Repository == "<none>", image.Tag == "<none>", image.Containers == "0", isID(image.ID), let size = bytes(image.UniqueSize) else { return nil }
            return Usage.Image(id: image.ID, bytes: size)
        }
        let builds = (answer.builds ?? []).filter { $0.InUse == "false" && $0.Shared == "false" }
        return Usage(buildCache: builds.reduce(0) { $0 + (bytes($1.Size) ?? 0) }, images: images)
    }

    private static func namelessID(_ line: Substring) -> String? {
        let words = line.split(separator: " ", maxSplits: 1)
        guard words.count == 2, isID(String(words[0])) else { return nil }
        let names = words[1].split(separator: "\"").filter { $0.contains("@") || $0.contains(":") }
        return names.allSatisfy { $0.hasPrefix("<none>") } ? String(words[0]) : nil
    }

    private static func isID(_ text: String) -> Bool {
        text.hasPrefix("sha256:") && text.count == 71 && text.dropFirst(7).allSatisfy { "0123456789abcdef".contains($0) }
    }

    /// Docker writes "1.23GB" and counts in thousands.
    static func bytes(_ text: String) -> Int64? {
        let units: [(String, Double)] = [("kB", 1e3), ("MB", 1e6), ("GB", 1e9), ("TB", 1e12), ("B", 1)]
        guard let (unit, factor) = units.first(where: { text.hasSuffix($0.0) }), let number = Double(text.dropLast(unit.count)),
              number >= 0, number < 1e6 else { return nil }
        return Int64(number * factor)
    }
}
