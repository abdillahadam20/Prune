import Foundation
import Testing
@testable import PruneCore

private func id(_ digit: Character) -> String { "sha256:" + String(repeating: digit, count: 64) }

/// Answers like Docker does, and notes what it was asked.
private final class FakeDocker: @unchecked Sendable {
    var asked: [[String]] = []
    var isRunning = true
    var refuses = false
    var images = ["a": "<none>", "b": "<none>", "c": "<none>", "d": "shop"]
    var builds = ["1.5GB false false", "500MB false false", "2GB true false", "3GB false true"]

    var containers = #"[{"ID":"aaaaaaaaaaaa","Names":"web","Status":"Up 3 hours","Size":"1.2kB (virtual 98MB)"},{"ID":"bbbbbbbbbbbb","Names":"old","Status":"Exited (0) 3 days ago","Size":"5MB (virtual 98MB)"}]"#
    var volumes = #"[{"Name":"database","Links":"1","Size":"3GB"},{"Name":"unknown","Links":"N/A","Size":"N/A"},{"Name":"spare","Links":"0","Size":"2GB"},{"Name":"-f","Links":"0","Size":"1GB"}]"#

    var tool: DockerTool {
        DockerTool { [self] words, _ in
            asked.append(words)
            guard isRunning else { return nil }
            switch words.prefix(2).joined(separator: " ") {
            case "system df":
                let images = images.sorted { $0.key < $1.key }.map { key, name in
                    // b is used by a container that is stopped.
                    #"{"ID":"\#(id(Character(key)))","Repository":"\#(name)","Tag":"\#(name == "<none>" ? name : "latest")","Containers":"\#(key == "b" ? 1 : 0)","Size":"900MB","SharedSize":"100MB","UniqueSize":"800MB"}"#
                }
                let builds = builds.map { line in
                    let words = line.split(separator: " ")
                    return #"{"ID":"x","Size":"\#(words[0])","InUse":"\#(words[1])","Shared":"\#(words[2])"}"#
                }
                return #"{"images":[\#(images.joined(separator: ","))],"builds":[\#(builds.joined(separator: ","))],"containers":\#(containers),"volumes":\#(volumes)}"# + "\n"
            case "image inspect":
                // c was fetched by its digest.
                return words.dropFirst(4).map { $0 == id("c") ? #"\#($0) [] ["postgres@\#(id("9"))"]"# : "\($0) [] []" }.joined(separator: "\n")
            case "builder prune":
                if !refuses { builds.removeAll { $0.hasSuffix("false false") } }
                return ""
            case "image rm":
                if !refuses { for (key, name) in images where words.contains(id(Character(key))) || words.contains(name + ":latest") { images[key] = nil } }
                return ""
            case "container rm":
                if !refuses { containers = containers.replacingOccurrences(of: #",{"ID":"bbbbbbbbbbbb","Names":"old","Status":"Exited (0) 3 days ago","Size":"5MB (virtual 98MB)"}"#, with: "") }
                return ""
            case "volume rm":
                if !refuses { volumes = volumes.replacingOccurrences(of: #",{"Name":"spare","Links":"0","Size":"2GB"}"#, with: "") }
                return ""
            default: return nil
            }
        }
    }
}

@Test func findsWhatDockerCanMiss() {
    #expect(DockerScanner.contents(FakeDocker().tool)?.items == [DockerItem(part: .buildCache, bytes: 2_000_000_000), DockerItem(part: .images, bytes: 800_000_000)])
}

@Test func cleansOnlyTheBuildCache() {
    let docker = FakeDocker()
    #expect(DockerCleaner.clean(.buildCache, docker.tool) == .done(freed: 2_000_000_000, note: .insideDocker))
    #expect(docker.builds == ["2GB true false", "3GB false true"] && docker.images.count == 4)
}

@Test func deletesOnlyImagesNobodyNamedOrUses() {
    let docker = FakeDocker()
    #expect(DockerCleaner.clean(.images, docker.tool) == .done(freed: 800_000_000, note: .insideDocker))
    #expect(docker.images.keys.sorted() == ["b", "c", "d"] && docker.builds.count == 4)
    #expect(docker.asked.filter { $0[1] == "rm" } == [["image", "rm", id("a")]])
}

@Test func saysWhenDockerDidNothing() {
    let docker = FakeDocker()
    docker.refuses = true
    #expect(DockerCleaner.clean(.images, docker.tool) == .failed(.dockerRefused))
    docker.isRunning = false
    #expect(DockerCleaner.clean(.buildCache, docker.tool) == .skipped(.dockerClosed))
    #expect(DockerScanner.contents(docker.tool) == nil)
    // Two that read and two that delete. Never one for volumes or containers by itself.
    let commands = Set(docker.asked.map { $0.prefix(2).joined(separator: " ") })
    #expect(commands == ["system df", "image inspect", "image rm"] && !docker.asked.joined().contains { $0 == "-f" || $0 == "--force" })
}

@Test func staysOnThisMac() {
    #expect(DockerTool.isLocal("unix:///var/run/docker.sock"))
    for host in ["ssh://me@server", "tcp://10.0.0.2:2375", "tcp://localhost:2375", "", "unix://"] { #expect(!DockerTool.isLocal(host)) }
}

@Test func readsDockerSizes() {
    #expect(DockerScanner.bytes("0B") == 0 && DockerScanner.bytes("12.5kB") == 12_500 && DockerScanner.bytes("1.234GB") == 1_234_000_000)
    for text in ["N/A", "", "GB", "-1GB", "nanGB"] { #expect(DockerScanner.bytes(text) == nil) }
    // Podman answers to the same name with something else.
    #expect(DockerScanner.read("[]") == nil && DockerScanner.read("not json") == nil)
}

@Test func looksInsideDocker() throws {
    let docker = FakeDocker()
    let found = try #require(DockerScanner.contents(docker.tool))
    #expect(found.builds.map(\.canGo) == [false, false, true, true])
    // a has no name and no user; b is used, c was fetched by its digest and d has a name.
    #expect(found.images.filter(\.canGo).count == 1 && found.images.count == 4 && found.images.last?.name == "shop:latest")
    #expect(found.containers.map(\.name) == ["old", "web"] && found.containers.map(\.isInUse) == [false, true] && found.containers[0].bytes == 5_000_000)
    #expect(found.volumes.map(\.bytes) == [3_000_000_000, 2_000_000_000, 1_000_000_000, nil] && !found.volumes.contains { $0.canGo })
    docker.containers = "null"; docker.volumes = "[{}]"
    #expect(DockerScanner.contents(docker.tool)?.containers.isEmpty == true)
}

@Test func offersOnlyWhatNothingUses() throws {
    let found = try #require(DockerScanner.contents(FakeDocker().tool))
    // Not what runs, not what Docker is unsure about, and not a name that reads like an option.
    #expect(found.containers.compactMap(\.thing?.id) == ["bbbbbbbbbbbb"] && found.volumes.compactMap(\.thing?.id) == ["spare"])
    // The nameless one goes with the old images; b is used, and c was fetched by its digest.
    #expect(Set(found.images.compactMap(\.thing?.id)) == [id("c"), "shop:latest"])
    let docker = FakeDocker()
    for status in ["Up 3 hours (Paused)", "Restarting (1) 5 seconds ago", "Removal In Progress", ""] {
        docker.containers = #"[{"ID":"bbbbbbbbbbbb","Names":"old","Status":"\#(status)","Size":"5MB"}]"#
        #expect(DockerScanner.contents(docker.tool)?.containers.first?.thing == nil, "\(status)")
    }
}

@Test func deletesExactlyWhatWasPicked() throws {
    let docker = FakeDocker()
    let found = try #require(DockerScanner.contents(docker.tool))
    let container = try #require(found.containers.compactMap(\.thing).first), volume = try #require(found.volumes.compactMap(\.thing).first)
    let image = try #require(found.images.compactMap(\.thing).first { $0.name == "shop:latest" })
    #expect(DockerCleaner.delete(container, docker.tool) == .done(freed: 5_000_000, note: .insideDocker))
    #expect(DockerCleaner.delete(volume, docker.tool) == .done(freed: 2_000_000_000, note: .insideDocker))
    #expect(DockerCleaner.delete(image, docker.tool) == .done(freed: 800_000_000, note: .insideDocker))
    // Three commands, each with one name, and none by force.
    #expect(docker.asked.filter { !["system", "image inspect"].contains($0[0] == "system" ? "system" : $0.prefix(2).joined(separator: " ")) }
        == [["container", "rm", "bbbbbbbbbbbb"], ["volume", "rm", "spare"], ["image", "rm", "shop:latest"]])
    #expect(docker.images.keys.sorted() == ["a", "b", "c"] && docker.volumes.contains("database") && docker.containers.contains("web"))
    #expect(DockerCleaner.delete(volume, docker.tool) == .skipped(.changedSinceScan))
}

@Test func keepsAVolumeThatChanged() throws {
    let docker = FakeDocker()
    let volume = try #require(DockerScanner.contents(docker.tool)?.volumes.compactMap(\.thing).first)
    docker.refuses = true
    #expect(DockerCleaner.delete(volume, docker.tool) == .failed(.dockerRefused))
    docker.volumes = #"[{"Name":"spare","Links":"1","Size":"2GB"}]"#
    #expect(DockerCleaner.delete(volume, docker.tool) == .skipped(.changedSinceScan))
    docker.volumes = #"[{"Name":"spare","Links":"0","Size":"2.4GB"}]"#
    #expect(DockerCleaner.delete(volume, docker.tool) == .skipped(.changedSinceScan))
    #expect(docker.asked.filter { $0[0] == "volume" }.count == 1)
    docker.isRunning = false
    #expect(DockerCleaner.delete(volume, docker.tool) == .skipped(.dockerClosed))
}
