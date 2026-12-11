import XCTest
@testable import DreamCoSwiftPlatform

final class DreamCoSwiftPlatformTests: XCTestCase {
    func testEnvelopeSignatureMatchesCrossLanguageVector() throws {
        let payload = BuddyEnvelopePayload(taskID: "t1", targetRepository: "DreamCo-Technologies/Dreamcobots", objective: "cross-language-vector", issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: payload, key: Data("test-key".utf8))
        XCTAssertEqual(signed.signatureHex, "383b57f271466bfb5540ddafce9916c103792209d8d7c9c2053673c0455d6a9c")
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
    func testObjectiveLimitUsesUTF8BytesLikeRust() throws {
        let payload = BuddyEnvelopePayload(taskID: "t1", targetRepository: "DreamCo-Technologies/Dreamcobots", objective: String(repeating: "é", count: 4001), issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: payload, key: Data("test-key".utf8))
        XCTAssertFalse(signed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))
    }
}
