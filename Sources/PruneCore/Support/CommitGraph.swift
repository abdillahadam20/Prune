/// Which lane each commit sits in, and the lines that join it to its neighbours.
public enum CommitGraph {
    public struct Row: Equatable, Sendable {
        /// The commit's own lane.
        public var lane: Int
        /// Lanes that come in from above and end at this commit.
        public var incoming: [Int]
        /// Lanes that pass by.
        public var passing: [Int]
        /// Lanes that leave downwards, one for each parent.
        public var outgoing: [Int]
    }

    /// Commits must come newest first, children before parents.
    public static func rows(_ commits: [(hash: String, parents: [String])]) -> [Row] {
        // The commit each lane is on its way to.
        var lanes: [String?] = []
        func free() -> Int {
            if let gap = lanes.firstIndex(of: nil) { return gap }
            lanes.append(nil)
            return lanes.count - 1
        }
        return commits.map { commit in
            let incoming = lanes.indices.filter { lanes[$0] == commit.hash }
            let passing = lanes.indices.filter { lanes[$0] != nil && lanes[$0] != commit.hash }
            let lane = incoming.first ?? free()
            for index in incoming { lanes[index] = nil }
            var outgoing: [Int] = []
            for (index, parent) in commit.parents.enumerated() {
                if index == 0 {
                    lanes[lane] = parent
                    outgoing.append(lane)
                } else {
                    let target = lanes.firstIndex(of: parent) ?? free()
                    lanes[target] = parent
                    outgoing.append(target)
                }
            }
            return Row(lane: lane, incoming: incoming, passing: passing, outgoing: outgoing)
        }
    }
}
