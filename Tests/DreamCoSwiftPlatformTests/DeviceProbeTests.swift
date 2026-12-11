import XCTest
@testable import DreamCoSwiftPlatform

final class DeviceProbeTests: XCTestCase {
    func testCaptureReportsObservedResourcesWithoutClaimingAttestation() throws {
        let snapshot = try DeviceProbe.capture()
        XCTAssertTrue(snapshot.isUsableObservation)
        XCTAssertGreaterThan(snapshot.totalRAMBytes, 0)
        XCTAssertGreaterThan(snapshot.availableRAMBytes, 0)
        XCTAssertGreaterThan(snapshot.availableDiskBytes, 0)
        XCTAssertEqual(snapshot.verificationLevel, "local_os_observation_not_hardware_attestation")
        XCTAssertFalse(snapshot.deviceID.isEmpty)
    }

    func testOSObservationCannotPromoteItselfToTrustedDeviceVerification() throws {
        let snapshot = try DeviceProbe.capture()
        let profile = LocalDeviceProfile(snapshot: snapshot)
        XCTAssertFalse(profile.verified, "An OS observation must not be treated as hardware attestation.")
        let result = preflight(device: profile, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1))
        XCTAssertEqual(result.status, "BLOCKED_UNVERIFIED_DEVICE")
        XCTAssertFalse(result.executionStarted)
        XCTAssertTrue(result.requiresHumanApproval)
    }

    func testProbeRejectsUnavailableFilesystemPath() {
        let missing = URL(fileURLWithPath: "/this/path/should/not/exist/dreamco")
        XCTAssertThrowsError(try DeviceProbe.capture(at: missing))
    }
}
