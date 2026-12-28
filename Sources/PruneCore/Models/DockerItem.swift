/// The parts of Docker that Clean offers by itself. Containers and volumes are left out on purpose: they can hold the user's data.
public enum DockerPart: String, CaseIterable, Sendable {
    case buildCache, images

    public var name: String {
        switch self {
        case .buildCache: tr("Docker build cache", "Cache build Docker")
        case .images: tr("Old Docker images", "Image Docker lama")
        }
    }

    public var detail: String {
        switch self {
        case .buildCache: tr("Steps Docker kept from earlier builds", "Langkah yang disimpan Docker dari build sebelumnya")
        case .images: tr("Images without a name that no container uses", "Image tanpa nama yang tidak dipakai container mana pun")
        }
    }
}

public struct DockerItem: Equatable, Sendable {
    public var part: DockerPart
    /// What Docker says would come free.
    public var bytes: Int64
}

/// One container, volume or image that nothing uses. Never ticked for the user: only they know what is in it.
public struct DockerThing: Equatable, Sendable {
    /// In the order they can go: a container holds on to its image and its volumes.
    public enum Kind: Int, CaseIterable, Sendable { case container, volume, image }

    public var kind: Kind
    /// What Docker is asked to delete.
    public var id: String
    public var name: String
    /// Nil when Docker does not know.
    public var bytes: Int64?
    /// Two names can belong to the same image. It is only gone when both are.
    var imageID: String?
}

/// What Docker holds.
public struct DockerContents: Equatable, Sendable {
    public var builds: [Entry]
    public var images: [Entry]
    public var containers: [Entry]
    public var volumes: [Entry]

    /// What Clean offers by itself.
    public var items: [DockerItem] {
        [DockerItem(part: .buildCache, bytes: size(builds)), DockerItem(part: .images, bytes: size(images))].filter { $0.bytes > 0 }
    }

    private func size(_ entries: [Entry]) -> Int64 { entries.reduce(0) { $0 + ($1.canGo ? $1.bytes ?? 0 : 0) } }

    public func entries(_ kind: DockerThing.Kind) -> [Entry] {
        switch kind { case .container: containers; case .volume: volumes; case .image: images }
    }

    public mutating func remove(_ part: DockerPart) {
        if part == .buildCache { builds.removeAll(where: \.canGo) } else { images.removeAll(where: \.canGo) }
    }

    public mutating func remove(_ thing: DockerThing) {
        for list in [\Self.containers, \.volumes, \.images] { self[keyPath: list].removeAll { $0.thing == thing } }
    }

    public struct Entry: Equatable, Sendable {
        public var name: String
        /// Docker's own words, such as "Exited (0) 3 days ago". Empty when there is nothing to add.
        public var detail: String
        /// Nil when Docker does not know.
        public var bytes: Int64?
        public var isInUse: Bool
        /// Belongs to what Clean offers by itself.
        public var canGo: Bool
        /// Set when the user may pick it.
        public var thing: DockerThing?
        /// Only for images.
        var imageID: String?
    }
}
