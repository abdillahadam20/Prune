import Foundation

public enum ByteFormat {
    public static func gigabytes(_ bytes: Int64) -> String {
        let value = Double(bytes) / 1_000_000_000
        return value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "id_ID"))) + " GB"
    }
}
