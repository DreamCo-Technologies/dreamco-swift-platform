import XCTest
@testable import DreamCoSwiftPlatform

final class DreamCoSwiftPlatformTests: XCTestCase {
    func testEnvelopeSignatureMatchesCrossLanguageVector() throws {
        let payload = BuddyEnvelopePayload(taskID: "t1", targetRepository: "DreamCo-Technologies/dreamco-swift-platform", objective: "preflight", issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: payload, key: Data("test-key".utf8))
        XCTAssertEqual(signed.signatureHex, "a7e94898e504e44db4178ba6a0bc4fc303e8f221c3fb14486f597cfc54d91ec5")
        XCTAssertTrue(signed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/dreamco-swift-platform"))
        XCTAssertFalse(signed.verify(key: Data("wrong".utf8), expectedRepository: "DreamCo-Technologies/dreamco-swift-platform"))
    }

    func testVerifiedLocalDevicePassesWithoutStartingExecution() {
        let device = LocalDeviceProfile(deviceID: "apple-silicon", verified: true, availableRAMBytes: 16_000, availableDiskBytes: 20_000)
        let result = preflight(device: device, requirements: ModelRequirements(minimumRAMBytes: 8_000, minimumDiskBytes: 10_000))
        XCTAssertEqual(result.status, "READY_FOR_APPROVAL")
        XCTAssertFalse(result.executionStarted)
    }

    func testUnverifiedDeviceAndRemoteDownloadAreBlocked() {
        let device = LocalDeviceProfile(deviceID: "unknown", verified: false, availableRAMBytes: 64_000, availableDiskBytes: 64_000)
        XCTAssertEqual(preflight(device: device, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1)).status, "BLOCKED_UNVERIFIED_DEVICE")
        let verified = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 64_000, availableDiskBytes: 64_000)
        XCTAssertEqual(preflight(device: verified, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1, remoteDownloadRequested: true)).status, "BLOCKED_REMOTE_DOWNLOAD_APPROVAL")
    }
}
