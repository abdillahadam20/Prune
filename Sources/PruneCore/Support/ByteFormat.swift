import Foundation

public enum ByteFormat {
    public static func gigabytes(_ bytes: Int64) -> String {
        if bytes == 0 { return "0 GB" }
        // Below 0,1 GB the decimal would round to a misleading "0,0 GB".
        if bytes > 0, bytes < 100_000_000 { return number(max(Double(bytes) / 1_000_000, 1), digits: 0) + " MB" }
        let value = Double(bytes) / 1_000_000_000
        return number(value) + " GB"
    }

    /// Memory is sold and shown in binary gigabytes (a "16 GB" Mac), unlike disks.
    public static func memory(_ bytes: Int64, digits: Int = 1, unit: Bool = true) -> String {
        number(Double(bytes) / 1_073_741_824, digits: digits) + (unit ? " GB" : "")
    }

    /// What one app uses: "520 MB", or "1,2 GB" from a gigabyte up.
    public static func appMemory(_ bytes: Int64) -> String {
        bytes >= 1_073_741_824 ? memory(bytes) : number(Double(bytes) / 1_048_576, digits: 0) + " MB"
    }

    private static func number(_ value: Double, digits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(Locale(identifier: "id_ID")))
    }
}
