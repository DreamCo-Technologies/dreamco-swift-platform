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
}

public struct SignedBuddyEnvelope: Equatable {
    public let payload: BuddyEnvelopePayload
    public let signatureHex: String

    public init(payload: BuddyEnvelopePayload, key: Data) throws {
        guard !key.isEmpty else { throw EnvelopeError.missingKey }
        let code = HMAC<SHA256>.authenticationCode(for: try payload.canonicalData(), using: SymmetricKey(data: key))
        self.payload = payload
        self.signatureHex = Data(code).map { String(format: "%02x", $0) }.joined()
    }

    public func verify(key: Data, expectedRepository: String) -> Bool {
        guard !key.isEmpty,
              payload.schema == "dreamco.buddy_envelope.v1",
              payload.targetRepository == expectedRepository,
              !payload.taskID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !payload.objective.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              payload.objective.utf8.count <= 8000,
              let signature = Data(hex: signatureHex),
              let canonical = try? payload.canonicalData() else { return false }
        return HMAC<SHA256>.isValidAuthenticationCode(signature, authenticating: canonical, using: SymmetricKey(data: key))
    }
}

public enum EnvelopeError: Error { case missingKey }

private extension Data {
    init?(hex: String) {
        guard hex.count.isMultiple(of: 2) else { return nil }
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
