import XCTest
@testable import DreamCoSwiftPlatform
final class CapabilityGateTests: XCTestCase {
    func testAllowsSafeDevice() {
        XCTAssertEqual(CapabilityGate.evaluate(DeviceSnapshot(availableMemoryMB: 4096, freeDiskGB: 20, isLowPowerMode: false)), .allow)
    }
    func testDefersLowMemory() {
        XCTAssertEqual(CapabilityGate.evaluate(DeviceSnapshot(availableMemoryMB: 128, freeDiskGB: 20, isLowPowerMode: false)), .deferWork(reason: "insufficient available memory"))
    }
    func testDefersLowPower() {
        XCTAssertEqual(CapabilityGate.evaluate(DeviceSnapshot(availableMemoryMB: 4096, freeDiskGB: 20, isLowPowerMode: true)), .deferWork(reason: "low power mode is active"))
    }
}
