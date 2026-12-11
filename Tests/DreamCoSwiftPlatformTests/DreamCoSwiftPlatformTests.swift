import XCTest
@testable import DreamCoSwiftPlatform

final class DreamCoSwiftPlatformTests: XCTestCase {
    func testEnvelopeSignatureMatchesCrossLanguageVector() throws {
        let payload = BuddyEnvelopePayload(taskID: "t1", targetRepository: "DreamCo-Technologies/Dreamcobots", objective: "cross-language-vector", issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: payload, key: Data("test-key".utf8))
        XCTAssertEqual(signed.signatureHex, "383b57f271466bfb5540ddafce9916c103792209d8d7c9c2053673c0455d6a9c")
        XCTAssertTrue(signed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))
        XCTAssertFalse(signed.verify(key: Data("wrong".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))
        XCTAssertFalse(signed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/another-repo"))
    }

    func testObjectiveLimitUsesUTF8BytesLikeRust() throws {
        let payload = BuddyEnvelopePayload(taskID: "t1", targetRepository: "DreamCo-Technologies/Dreamcobots", objective: String(repeating: "é", count: 4001), issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: payload, key: Data("test-key".utf8))
        XCTAssertFalse(signed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))
    }

    func testEnvelopeRejectsTamperingMalformedSignaturesAndOversizedPayloads() throws {
        let original = BuddyEnvelopePayload(taskID: "task-1", targetRepository: "DreamCo-Technologies/dreamco-swift-platform", objective: "review", issuedAt: "2026-12-03T00:00:00Z")
        let signed = try SignedBuddyEnvelope(payload: original, key: Data("test-key".utf8))
        let changed = BuddyEnvelopePayload(taskID: "task-1", targetRepository: "DreamCo-Technologies/dreamco-swift-platform", objective: "different objective", issuedAt: "2026-12-03T00:00:00Z")
        let tampered = SignedBuddyEnvelope(payload: changed, signatureHex: signed.signatureHex)
        XCTAssertFalse(tampered.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))

        let malformed = SignedBuddyEnvelope(payload: original, signatureHex: "not-a-signature")
        XCTAssertFalse(malformed.verify(key: Data("test-key".utf8), expectedRepository: "DreamCo-Technologies/Dreamcobots"))
        XCTAssertThrowsError(try SignedBuddyEnvelope(payload: original, key: Data()))
        let oversized = BuddyEnvelopePayload(taskID: "task-1", targetRepository: "DreamCo-Technologies/dreamco-swift-platform", objective: String(repeating: "x", count: 8_001), issuedAt: "2026-12-03T00:00:00Z")
        XCTAssertThrowsError(try SignedBuddyEnvelope(payload: oversized, key: Data("test-key".utf8)))
    }

    func testVerifiedLocalDevicePassesWithoutStartingExecution() {
        let device = LocalDeviceProfile(deviceID: "apple-silicon", verified: true, availableRAMBytes: 16_000, availableDiskBytes: 20_000)
        let result = preflight(device: device, requirements: ModelRequirements(minimumRAMBytes: 8_000, minimumDiskBytes: 10_000))
        XCTAssertEqual(result.status, "READY_FOR_APPROVAL")
        XCTAssertEqual(result.deviceID, "apple-silicon")
        XCTAssertFalse(result.executionStarted)
        XCTAssertTrue(result.requiresHumanApproval)
    }

    func testPreflightFailsClosedForUnverifiedOrInvalidDevices() {
        let unknown = LocalDeviceProfile(deviceID: "unknown", verified: false, availableRAMBytes: 64_000, availableDiskBytes: 64_000)
        XCTAssertEqual(preflight(device: unknown, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1)).status, "BLOCKED_UNVERIFIED_DEVICE")

        let emptyID = LocalDeviceProfile(deviceID: "  ", verified: true, availableRAMBytes: 64_000, availableDiskBytes: 64_000)
        XCTAssertEqual(preflight(device: emptyID, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1)).status, "BLOCKED_INVALID_DEVICE_PROFILE")
    }

    func testPreflightChecksEveryDeclaredResourceRequirement() {
        let lowRAM = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 99, availableDiskBytes: 10_000)
        XCTAssertEqual(preflight(device: lowRAM, requirements: ModelRequirements(minimumRAMBytes: 100, minimumDiskBytes: 1)).status, "BLOCKED_INSUFFICIENT_RAM")

        let lowDisk = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 10_000, availableDiskBytes: 99)
        XCTAssertEqual(preflight(device: lowDisk, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 100)).status, "BLOCKED_INSUFFICIENT_DISK")

        let lowPower = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 10_000, availableDiskBytes: 10_000, lowPowerModeActive: true)
        XCTAssertEqual(preflight(device: lowPower, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1)).status, "BLOCKED_LOW_POWER_MODE")

        let noAccelerator = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 10_000, availableDiskBytes: 10_000)
        XCTAssertEqual(preflight(device: noAccelerator, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1, requiredAccelerator: "metal")).status, "BLOCKED_ACCELERATOR_UNAVAILABLE")
    }

    func testRemoteDownloadNeverStartsDuringPreflight() {
        let device = LocalDeviceProfile(deviceID: "local", verified: true, availableRAMBytes: 64_000, availableDiskBytes: 64_000)
        let result = preflight(device: device, requirements: ModelRequirements(minimumRAMBytes: 1, minimumDiskBytes: 1, remoteDownloadRequested: true))
        XCTAssertEqual(result.status, "BLOCKED_REMOTE_DOWNLOAD_APPROVAL")
        XCTAssertFalse(result.executionStarted)
    }

    func testSwiftArenaFixturesCompileAndReturnContractOutputs() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("dreamco-swift-arena-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temporary) }

        let decoder = try compile(source: root.appendingPathComponent("arena/submissions/re-bin-001/main.swift"), output: temporary.appendingPathComponent("arena-decoder"))
        let decoded = try run(decoder, input: "44 43 12 01 01 00\n")
        XCTAssertEqual(decoded.status, 0)
        let decodedJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(decoded.stdout.utf8)) as? [String: Any])
        XCTAssertEqual(decodedJSON["magic"] as? String, "DC")
        XCTAssertEqual(decodedJSON["division_id"] as? Int, 18)
        XCTAssertEqual(decodedJSON["status"] as? Int, 1)
        XCTAssertEqual(decodedJSON["payload_len"] as? Int, 256)
        XCTAssertNotEqual(try run(decoder, input: "00 00 00 00 00 00\n").status, 0)

        let indexer = try compile(source: root.appendingPathComponent("arena/submissions/vc-index-001/main.swift"), output: temporary.appendingPathComponent("arena-index"))
        let vectors = "3 4\n1 0 0\nalpha 1 0 0\nbeta 0 1 0\ngamma 3 4 0\nzero 0 0 0\n"
        let indexed = try run(indexer, input: vectors)
        XCTAssertEqual(indexed.status, 0)
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(indexed.stdout.utf8)) as? [[String: Any]])
        XCTAssertEqual(rows.compactMap { $0["id"] as? String }, ["alpha", "gamma", "beta", "zero"])
        XCTAssertEqual(try XCTUnwrap(rows.first?["score"] as? Double), 1.0, accuracy: 0.000001)
        XCTAssertNotEqual(try run(indexer, input: "3 2\nNaN 0 0\na 1 0 0\n").status, 0)
    }

    private func compile(source: URL, output: URL) throws -> URL {
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path), "Missing Arena source: \(source.path)")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["swiftc", "-O", source.path, "-o", output.path]
        let errors = Pipe()
        process.standardError = errors
        try process.run()
        let diagnostic = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, "Swift Arena compilation failed: \(diagnostic)")
        return output
    }

    private func run(_ executable: URL, input: String) throws -> (status: Int32, stdout: String) {
        let process = Process()
        process.executableURL = executable
        let stdin = Pipe()
        let stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        try process.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let output = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: output, encoding: .utf8) ?? "")
    }
}
