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
    /// Nil when Docker is not running. It is never started for this.
    public static func contents() -> DockerContents? { DockerTool.onThisMac().flatMap(contents) }

    static func contents(_ tool: DockerTool) -> DockerContents? {
        guard let text = list(tool), let answer = decode(text) else { return nil }
        let nameless = Set(usage(tool, text)?.images.map(\.id) ?? [])
        let sorted = { (entries: [DockerContents.Entry]) in entries.sorted { ($0.bytes ?? 0) > ($1.bytes ?? 0) } }
        return DockerContents(
            builds: sorted((answer.builds ?? []).map {
                .init(name: $0.Description.flatMap { $0.isEmpty ? nil : $0 } ?? $0.CacheType ?? "", detail: $0.LastUsedSince ?? "",
                      bytes: bytes($0.Size), isInUse: $0.InUse != "false", canGo: $0.canGo)
            }),
            images: sorted((answer.images ?? []).map { image in
                let name = image.Repository == "<none>" ? "" : image.Tag == "<none>" ? image.Repository : "\(image.Repository):\(image.Tag)"
                let size = bytes(image.UniqueSize), isInUse = image.Containers != "0", canGo = nameless.contains(image.ID)
                // By name when it has one: another name for the same image then stays.
                let id = image.Tag == "<none>" || name.isEmpty ? image.ID : name
                let canPick = !isInUse && !canGo && isID(image.ID) && isWord(id, "._-/:")
                return .init(name: name, detail: image.CreatedSince ?? "", bytes: size, isInUse: isInUse, canGo: canGo,
                             thing: canPick ? DockerThing(kind: .image, id: id, name: name, bytes: size, imageID: image.ID) : nil, imageID: image.ID)
            }),
            containers: sorted((answer.containers ?? []).map { container in
                // "1.2kB (virtual 98MB)": the second number is its image.
                let size = bytes(String((container.Size ?? "").prefix { $0 != " " })), name = container.Names ?? "", status = container.Status ?? ""
                // Paused and restarting ones are still in use.
                let isInUse = !["Exited", "Created", "Dead"].contains { status.hasPrefix($0) }
                let id = container.ID ?? ""
                return .init(name: name, detail: status, bytes: size, isInUse: isInUse, canGo: false,
                             thing: !isInUse && id.count >= 12 && isWord(id, "") ? DockerThing(kind: .container, id: id, name: name, bytes: size) : nil)
            }),
            volumes: sorted((answer.volumes ?? []).map { volume in
                let size = bytes(volume.Size ?? ""), name = volume.Name ?? "", isInUse = volume.Links != "0"
                return .init(name: name, detail: "", bytes: size, isInUse: isInUse, canGo: false,
                             thing: !isInUse && isWord(name, "._-") ? DockerThing(kind: .volume, id: name, name: name, bytes: size) : nil)
            }))
    }

    /// Letters and numbers, with some signs inside. Never something Docker could read as an option.
    private static func isWord(_ text: String, _ signs: String) -> Bool {
        let isPlain = { (character: Character) in character.isASCII && (character.isLetter || character.isNumber) }
        return text.first.map(isPlain) == true && text.allSatisfy { isPlain($0) || signs.contains($0) }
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
        list(tool).flatMap { usage(tool, $0) }
    }

    private static func list(_ tool: DockerTool) -> String? {
        let format = #"{"images":{{json .Images}},"builds":{{json .BuildCache}},"containers":{{json .Containers}},"volumes":{{json .Volumes}}}"#
        return tool.run(["system", "df", "--verbose", "--format", format], 30)
    }

    private static func usage(_ tool: DockerTool, _ text: String) -> Usage? {
        guard var usage = read(text) else { return nil }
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
        var containers: [Container]?
        var volumes: [Volume]?

        struct Image: Decodable {
            var ID, Repository, Tag, Containers, UniqueSize: String
            var CreatedSince: String?
        }
        struct Build: Decodable {
            var Size, InUse, Shared: String
            var Description, CacheType, LastUsedSince: String?
            var canGo: Bool { InUse == "false" && Shared == "false" }
        }
        // A field that is missing is no reason to stop. It only cannot be picked then.
        struct Container: Decodable { var ID, Names, Status, Size: String? }
        struct Volume: Decodable { var Name, Links, Size: String? }
    }

    private static func decode(_ text: String) -> Answer? { try? JSONDecoder().decode(Answer.self, from: Data(text.utf8)) }

    static func read(_ text: String) -> Usage? {
        guard let answer = decode(text) else { return nil }
        let images = (answer.images ?? []).compactMap { image -> Usage.Image? in
            // Unknown is "N/A", and then it may be in use.
            guard image.Repository == "<none>", image.Tag == "<none>", image.Containers == "0", isID(image.ID), let size = bytes(image.UniqueSize) else { return nil }
            return Usage.Image(id: image.ID, bytes: size)
        }
        let builds = (answer.builds ?? []).filter(\.canGo)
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
