import XCTest
@testable import DreamCoSwiftPlatform

final class DeviceProbeTests: XCTestCase {
    func testCaptureReportsObservedResourcesWithoutClaimingAttestation() throws {
        let snapshot = try DeviceProbe.capture()
        XCTAssertTrue(snapshot.verified)
        XCTAssertGreaterThan(snapshot.totalRAMBytes, 0)
        XCTAssertGreaterThan(snapshot.availableRAMBytes, 0)
        XCTAssertGreaterThan(snapshot.availableDiskBytes, 0)
        XCTAssertEqual(snapshot.verificationLevel, "local_os_observation_not_hardware_attestation")
        XCTAssertFalse(snapshot.deviceID.isEmpty)
    }

    func testProbeCanFeedApprovalOnlyPreflight() throws {
        let profile = LocalDeviceProfile(snapshot: try DeviceProbe.capture())
        let result = preflight(device: profile, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1))
        XCTAssertEqual(result.status, "READY_FOR_APPROVAL")
        XCTAssertFalse(result.executionStarted)
        XCTAssertTrue(result.requiresHumanApproval)
    }
}
