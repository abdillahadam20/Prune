import Foundation
import Testing
@testable import PruneCore

@Test func describesThisMac() throws {
    let device = DeviceScanner.scan()
    #expect(device.memory > 1_000_000_000 && device.system.hasPrefix("macOS "))
    #expect(device.model?.isEmpty == false && device.chip?.isEmpty == false)
    #expect(DeviceScanner.name(from: Data("Mac mini\0\0".utf8)) == "Mac mini" && DeviceScanner.name(from: Data([0])) == nil)
}

@Test func saysNothingWhenADiskDoesNot() throws {
    let health = { (status: String?) in
        DeviceScanner.health(diskutil: try! PropertyListSerialization.data(fromPropertyList: status.map { ["SMARTStatus": $0] } ?? [:], format: .xml, options: 0))
    }
    #expect(health("Verified") == .good && health("Failing") == .failing)
    #expect(health("Not Supported") == nil && health(nil) == nil && DeviceScanner.health(diskutil: Data()) == nil)
}
