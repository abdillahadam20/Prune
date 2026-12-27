/// The only parts of Docker that Prune may ever clean. Volumes and containers are left out on purpose: they hold the user's data.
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

/// What Docker holds, only to look at. Named images, containers and volumes can never be ticked.
public struct DockerContents: Equatable, Sendable {
    public var builds: [Entry]
    public var images: [Entry]
    public var containers: [Entry]
    public var volumes: [Entry]

    public struct Entry: Equatable, Sendable {
        public var name: String
        /// Docker's own words, such as "Exited (0) 3 days ago". Empty when there is nothing to add.
        public var detail: String
        /// Nil when Docker does not know.
        public var bytes: Int64?
        public var isInUse: Bool
        /// Belongs to what Clean offers.
        public var canGo: Bool
    }
}
