import Foundation
import CryptoKit

public struct BuddyEnvelopePayload: Codable, Equatable {
    public let schema: String
    public let taskID: String
    public let targetRepository: String
    public let objective: String
    public let issuedAt: String
    public let inputs: [String: String]

    public init(taskID: String, targetRepository: String, objective: String, issuedAt: String, inputs: [String: String] = [:]) {
        self.schema = "dreamco.buddy_envelope.v1"
        self.taskID = taskID
        self.targetRepository = targetRepository
        self.objective = objective
        self.issuedAt = issuedAt
        self.inputs = inputs
    }

    public func canonicalData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    fileprivate var isWithinContractLimits: Bool {
        !taskID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        taskID.utf8.count <= 128 &&
        !targetRepository.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        targetRepository.utf8.count <= 256 &&
        !objective.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        objective.utf8.count <= 8_000 &&
        !issuedAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        issuedAt.utf8.count <= 64 &&
        inputs.count <= 64 &&
        inputs.allSatisfy { key, value in
            !key.isEmpty && key.utf8.count <= 128 && value.utf8.count <= 4_096
        }
    }
}

public struct SignedBuddyEnvelope: Equatable {
    public let payload: BuddyEnvelopePayload
    public let signatureHex: String

    /// Reconstructs an envelope received from an untrusted transport.
    /// Call verify(key:expectedRepository:) before trusting or executing it.
    public init(payload: BuddyEnvelopePayload, signatureHex: String) {
        self.payload = payload
        self.signatureHex = signatureHex
    }

    public init(payload: BuddyEnvelopePayload, key: Data) throws {
        guard !key.isEmpty else { throw EnvelopeError.missingKey }
        guard payload.isWithinContractLimits else { throw EnvelopeError.invalidPayload }
        let canonical = try payload.canonicalData()
        guard canonical.count <= 65_536 else { throw EnvelopeError.invalidPayload }
        let code = HMAC<SHA256>.authenticationCode(for: canonical, using: SymmetricKey(data: key))
        self.payload = payload
        self.signatureHex = Data(code).map { String(format: "%02x", $0) }.joined()
    }

    public func verify(key: Data, expectedRepository: String) -> Bool {
        guard !key.isEmpty,
              payload.schema == "dreamco.buddy_envelope.v1",
              payload.isWithinContractLimits,
              payload.targetRepository == expectedRepository,
              signatureHex.utf8.count == 64,
              let signature = Data(hex: signatureHex),
              let canonical = try? payload.canonicalData(),
              canonical.count <= 65_536 else { return false }
        return HMAC<SHA256>.isValidAuthenticationCode(signature, authenticating: canonical, using: SymmetricKey(data: key))
    }
}

public enum EnvelopeError: Error {
    case missingKey
    case invalidPayload
}

private extension Data {
    init?(hex: String) {
        guard hex.utf8.count == 64, hex.utf8.allSatisfy({
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }) else { return nil }
        var result = Data()
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            result.append(byte)
            index = next
        }
        self = result
    }
}
