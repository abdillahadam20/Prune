import CoreGraphics

/// Splits a rectangle into tiles whose areas match the given weights.
public enum Treemap {
    /// Expects weights from big to small. Cuts the longer side into two halves of about equal weight, again and again.
    public static func tiles(_ weights: [Double], in area: CGRect) -> [CGRect] {
        guard weights.count > 1 else { return weights.isEmpty ? [] : [area] }
        let total = weights.reduce(0, +)
        guard total > 0 else { return weights.map { _ in .zero } }
        var count = 1
        var sum = weights[0]
        while count < weights.count - 1, sum + weights[count] <= total / 2 {
            sum += weights[count]
            count += 1
        }
        let wide = area.width >= area.height
        let (first, second) = area.divided(atDistance: (wide ? area.width : area.height) * sum / total, from: wide ? .minXEdge : .minYEdge)
        return tiles(Array(weights[..<count]), in: first) + tiles(Array(weights[count...]), in: second)
    }
}
