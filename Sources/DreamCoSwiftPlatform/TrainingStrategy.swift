import Foundation
import CryptoKit

public enum TrainingStrategyError: Error, Equatable {
    case invalidConfiguration(String)
    case invalidDatasetBinding(String)
    case incomparableMetrics
    case invalidCheckpoint(String)
}

public enum TrainingMetricDirection: String, Codable {
    case minimize
    case maximize
}

public struct TrainingRecord: Codable, Equatable {
    public let recordID: String
    public let datasetID: String
    public let splitID: String
    public let text: String

    public init(recordID: String, datasetID: String, splitID: String, text: String) {
        self.recordID = recordID
        self.datasetID = datasetID
        self.splitID = splitID
        self.text = text
    }
}

public struct TrainingMetricResult: Codable, Equatable {
    public let metricName: String
    public let value: Double
    public let direction: TrainingMetricDirection
    public let suiteID: String
    public let splitID: String
    public let sampleCount: Int
    public let splitRole: String

    public init(metricName: String, value: Double, direction: TrainingMetricDirection,
                suiteID: String, splitID: String, sampleCount: Int,
                splitRole: String = "private_holdout") throws {
        guard !metricName.isEmpty, !suiteID.isEmpty, !splitID.isEmpty else {
            throw TrainingStrategyError.invalidConfiguration("Metric identity fields are required.")
        }
        guard value.isFinite, sampleCount > 0, splitRole == "private_holdout" else {
            throw TrainingStrategyError.invalidConfiguration("Metric values must be finite and measured on a non-empty private holdout.")
        }
        self.metricName = metricName
        self.value = value
        self.direction = direction
        self.suiteID = suiteID
        self.splitID = splitID
        self.sampleCount = sampleCount
        self.splitRole = splitRole
    }

    public func improvement(over baseline: TrainingMetricResult) throws -> Double {
        guard metricName == baseline.metricName,
              suiteID == baseline.suiteID,
              splitID == baseline.splitID,
              splitRole == baseline.splitRole,
              direction == baseline.direction,
              sampleCount == baseline.sampleCount else {
            throw TrainingStrategyError.incomparableMetrics
        }
        switch direction {
        case .minimize:
            return baseline.value - value
        case .maximize:
            return value - baseline.value
        }
    }
}

public struct VerifiedDatasetSplit: Codable, Equatable {
    public let datasetID: String
    public let manifestSHA256: String
    public let splitID: String
    public let loaderSplitID: String
    public let dataPlane: String
    public let licenseID: String
    public let rightsReceiptSHA256: String
    public let provenanceReceiptSHA256: String
    public let splitReceiptSHA256: String
    public let rightsVerified: Bool
    public let provenanceVerified: Bool
    public let splitHashVerified: Bool
    public let isHoldout: Bool
    public let trainingApproved: Bool

    public init(datasetID: String, manifestSHA256: String, splitID: String, loaderSplitID: String,
                dataPlane: String, licenseID: String, rightsReceiptSHA256: String,
                provenanceReceiptSHA256: String, splitReceiptSHA256: String,
                rightsVerified: Bool, provenanceVerified: Bool, splitHashVerified: Bool,
                isHoldout: Bool, trainingApproved: Bool) {
        self.datasetID = datasetID
        self.manifestSHA256 = manifestSHA256
        self.splitID = splitID
        self.loaderSplitID = loaderSplitID
        self.dataPlane = dataPlane
        self.licenseID = licenseID
        self.rightsReceiptSHA256 = rightsReceiptSHA256
        self.provenanceReceiptSHA256 = provenanceReceiptSHA256
        self.splitReceiptSHA256 = splitReceiptSHA256
        self.rightsVerified = rightsVerified
        self.provenanceVerified = provenanceVerified
        self.splitHashVerified = splitHashVerified
        self.isHoldout = isHoldout
        self.trainingApproved = trainingApproved
    }

    public func validate(role: String) throws {
        let allowedLicenses: Set<String> = [
            "MIT", "Apache-2.0", "BSD-2-Clause", "BSD-3-Clause",
            "CC-BY-4.0", "PUBLIC-DOMAIN", "PROPRIETARY"
        ]
        let hashes = [manifestSHA256, rightsReceiptSHA256, provenanceReceiptSHA256, splitReceiptSHA256]
        let hashesAreValid = hashes.allSatisfy {
            $0.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil
        }
        guard !datasetID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !splitID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              loaderSplitID == splitID else {
            throw TrainingStrategyError.invalidDatasetBinding("Loader is not bound to its exact immutable split ID.")
        }
        guard hashesAreValid else {
            throw TrainingStrategyError.invalidDatasetBinding("Dataset manifest and verification receipts require SHA-256 identities.")
        }
        guard allowedLicenses.contains(licenseID) else {
            throw TrainingStrategyError.invalidDatasetBinding("Dataset license is not approved for commercial training.")
        }
        guard rightsVerified, provenanceVerified, splitHashVerified else {
            throw TrainingStrategyError.invalidDatasetBinding("Rights, provenance, and split hashes require independent verification.")
        }
        if role == "training" {
            let allowedPlanes: Set<String> = [
                "dreamco_owned_training", "licensed_training", "user_contributed_opt_in_training",
                "public_domain_training", "permissive_commercial_training", "proprietary_training"
            ]
            guard allowedPlanes.contains(dataPlane), !isHoldout, trainingApproved else {
                throw TrainingStrategyError.invalidDatasetBinding("Training split must be approved and cannot be a holdout.")
            }
        } else if role == "holdout" {
            guard dataPlane == "evaluation_only_holdout", isHoldout, !trainingApproved else {
                throw TrainingStrategyError.invalidDatasetBinding("Private holdout must be evaluation-only and blocked from training.")
            }
        } else {
            throw TrainingStrategyError.invalidDatasetBinding("Unknown dataset split role.")
        }
    }
}

public struct VerifiedDataSplitBinding: Codable, Equatable {
    public let training: VerifiedDatasetSplit
    public let privateHoldout: VerifiedDatasetSplit

    public init(training: VerifiedDatasetSplit, privateHoldout: VerifiedDatasetSplit) {
        self.training = training
        self.privateHoldout = privateHoldout
    }

    public func validate(trainRecords: [TrainingRecord], holdoutRecords: [TrainingRecord],
                         expectedHoldoutSplitID: String) throws {
        try training.validate(role: "training")
        try privateHoldout.validate(role: "holdout")
        guard training.datasetID != privateHoldout.datasetID,
              training.splitID != privateHoldout.splitID,
              privateHoldout.splitID == expectedHoldoutSplitID else {
            throw TrainingStrategyError.invalidDatasetBinding("Training and private holdout identities must be separate and match the requested holdout.")
        }
        guard !trainRecords.isEmpty, !holdoutRecords.isEmpty else {
            throw TrainingStrategyError.invalidDatasetBinding("Non-empty training and private holdout records are required.")
        }

        func validateRecords(_ records: [TrainingRecord], split: VerifiedDatasetSplit) throws -> Set<String> {
            var identifiers = Set<String>()
            for record in records {
                guard record.datasetID == split.datasetID, record.splitID == split.splitID else {
                    throw TrainingStrategyError.invalidDatasetBinding("Loader returned a record outside its verified dataset split.")
                }
                guard !record.recordID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      identifiers.insert(record.recordID).inserted else {
                    throw TrainingStrategyError.invalidDatasetBinding("Record IDs must be non-empty and unique within each split.")
                }
            }
            return identifiers
        }

        let trainIDs = try validateRecords(trainRecords, split: training)
        let holdoutIDs = try validateRecords(holdoutRecords, split: privateHoldout)
        guard trainIDs.isDisjoint(with: holdoutIDs) else {
            throw TrainingStrategyError.invalidDatasetBinding("Training/private-holdout record leakage detected.")
        }
    }
}

public struct TrainingStepMetrics: Codable, Equatable {
    public let tokensProcessed: Int
    public let values: [String: Double]

    public init(tokensProcessed: Int, values: [String: Double] = [:]) throws {
        guard tokensProcessed >= 0, values.values.allSatisfy({ $0.isFinite }) else {
            throw TrainingStrategyError.invalidConfiguration("Training metrics must be finite and token counts non-negative.")
        }
        self.tokensProcessed = tokensProcessed
        self.values = values
    }
}

public struct TrainingCheckpointManifest: Codable, Equatable {
    public let schema: String
    public let strategyID: String
    public let artifactPath: String
    public let sha256: String
    public let byteCount: Int

    public init(strategyID: String, artifactURL: URL, data: Data) throws {
        let digest = SHA256.hash(data: data)
        let hash = Data(digest).map { String(format: "%02x", $0) }.joined()
        guard !strategyID.isEmpty, !data.isEmpty, hash.count == 64 else {
            throw TrainingStrategyError.invalidCheckpoint("Checkpoint identity and non-empty bytes are required.")
        }
        self.schema = "dreamco.training_checkpoint.v1"
        self.strategyID = strategyID
        self.artifactPath = artifactURL.path
        self.sha256 = hash
        self.byteCount = data.count
    }

    public init(schema: String, strategyID: String, artifactPath: String, sha256: String, byteCount: Int) throws {
        guard schema == "dreamco.training_checkpoint.v1", !strategyID.isEmpty,
              !artifactPath.isEmpty, sha256.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil,
              byteCount > 0 else {
            throw TrainingStrategyError.invalidCheckpoint("Checkpoint manifest fields are invalid.")
        }
        self.schema = schema
        self.strategyID = strategyID
        self.artifactPath = artifactPath
        self.sha256 = sha256
        self.byteCount = byteCount
    }
}

public protocol TrainingStrategy {
    associatedtype PreparedBatch

    var strategyID: String { get }
    var collegeID: String { get }

    func prepareData(_ records: [TrainingRecord]) throws -> PreparedBatch
    func trainStep(_ batch: PreparedBatch) throws -> TrainingStepMetrics
    func evaluate(_ holdoutRecords: [TrainingRecord], suiteID: String, splitID: String) throws -> TrainingMetricResult
    /// Write a fresh, non-empty artifact to the supplied staging URL.
    func exportCheckpoint(to stagingURL: URL) throws -> TrainingCheckpointManifest
}

public struct TrainingCertificationEvidence: Codable, Equatable {
    public let schema: String
    public let strategyID: String
    public let baselineStrategyID: String
    public let collegeID: String
    public let divisionTarget: String
    public let baselineMetric: TrainingMetricResult
    public let candidateMetric: TrainingMetricResult
    public let improvementOverBaseline: Double
    public let passedGate: Bool
    public let promotionStatus: String
    public let tokensProcessed: Int
    public let wallClockSeconds: Double
    public let checkpoint: TrainingCheckpointManifest
    public let dataBinding: VerifiedDataSplitBinding
}

public enum TrainingCertification {
    public static func certify<Candidate: TrainingStrategy, Baseline: TrainingStrategy>(
        candidate: Candidate,
        baseline: Baseline,
        trainRecords: [TrainingRecord],
        holdoutRecords: [TrainingRecord],
        dataBinding: VerifiedDataSplitBinding,
        divisionTarget: String,
        suiteID: String,
        splitID: String,
        checkpointURL: URL,
        evidenceLedgerURL: URL,
        minimumImprovement: Double = 0
    ) throws -> TrainingCertificationEvidence {
        guard divisionTarget.range(of: "^(masterbot-[0-9]{3}|domain-[a-z0-9-]+)$", options: .regularExpression) != nil,
              !suiteID.isEmpty, !splitID.isEmpty else {
            throw TrainingStrategyError.invalidConfiguration("A canonical target, suite ID, and split ID are required.")
        }
        guard baseline.collegeID == "college_0_statistical" else {
            throw TrainingStrategyError.invalidConfiguration("Certification baseline must belong to College 0.")
        }
        guard minimumImprovement.isFinite, minimumImprovement >= 0 else {
            throw TrainingStrategyError.invalidConfiguration("Minimum improvement must be finite and non-negative.")
        }
        guard checkpointURL.resolvingSymlinksInPath().standardizedFileURL.path !=
                evidenceLedgerURL.resolvingSymlinksInPath().standardizedFileURL.path else {
            throw TrainingStrategyError.invalidCheckpoint("Checkpoint and evidence ledger must be different files.")
        }
        guard !FileManager.default.fileExists(atPath: checkpointURL.path) else {
            throw TrainingStrategyError.invalidCheckpoint("Checkpoint destination already exists; refusing to overwrite.")
        }

        try dataBinding.validate(trainRecords: trainRecords, holdoutRecords: holdoutRecords,
                                 expectedHoldoutSplitID: splitID)
        let started = ProcessInfo.processInfo.systemUptime
        let baselineBatch = try baseline.prepareData(trainRecords)
        let candidateBatch = try candidate.prepareData(trainRecords)
        _ = try baseline.trainStep(baselineBatch)
        let candidateMetrics = try candidate.trainStep(candidateBatch)
        let baselineMetric = try baseline.evaluate(holdoutRecords, suiteID: suiteID, splitID: splitID)
        let candidateMetric = try candidate.evaluate(holdoutRecords, suiteID: suiteID, splitID: splitID)
        guard baselineMetric.suiteID == suiteID, baselineMetric.splitID == splitID,
              candidateMetric.suiteID == suiteID, candidateMetric.splitID == splitID else {
            throw TrainingStrategyError.incomparableMetrics
        }
        let improvement = try candidateMetric.improvement(over: baselineMetric)

        let manager = FileManager.default
        try manager.createDirectory(at: checkpointURL.deletingLastPathComponent(),
                                    withIntermediateDirectories: true)
        try manager.createDirectory(at: evidenceLedgerURL.deletingLastPathComponent(),
                                    withIntermediateDirectories: true)
        let stagingURL = checkpointURL.deletingLastPathComponent()
            .appendingPathComponent(".\(checkpointURL.lastPathComponent).\(UUID().uuidString).staging")
        defer { try? manager.removeItem(at: stagingURL) }

        let exported = try candidate.exportCheckpoint(to: stagingURL)
        guard manager.fileExists(atPath: stagingURL.path),
              let attributes = try? manager.attributesOfItem(atPath: stagingURL.path),
              let size = attributes[.size] as? NSNumber, size.intValue > 0,
              let checkpointData = try? Data(contentsOf: stagingURL) else {
            throw TrainingStrategyError.invalidCheckpoint("Exporter must create a fresh, non-empty staging artifact.")
        }
        let actualHash = Data(SHA256.hash(data: checkpointData)).map { String(format: "%02x", $0) }.joined()
        guard exported.schema == "dreamco.training_checkpoint.v1",
              exported.strategyID == candidate.strategyID,
              exported.artifactPath == stagingURL.path,
              exported.sha256 == actualHash, exported.byteCount == checkpointData.count else {
            throw TrainingStrategyError.invalidCheckpoint("Exporter manifest does not match the staged checkpoint identity and bytes.")
        }
        let checkpoint = try TrainingCheckpointManifest(
            schema: exported.schema, strategyID: exported.strategyID,
            artifactPath: checkpointURL.path, sha256: actualHash, byteCount: checkpointData.count
        )
        try manager.moveItem(at: stagingURL, to: checkpointURL)
        let passed = improvement > minimumImprovement
        let evidence = TrainingCertificationEvidence(
            schema: "dreamco.training_evidence.v1",
            strategyID: candidate.strategyID,
            baselineStrategyID: baseline.strategyID,
            collegeID: candidate.collegeID,
            divisionTarget: divisionTarget,
            baselineMetric: baselineMetric,
            candidateMetric: candidateMetric,
            improvementOverBaseline: improvement,
            passedGate: passed,
            promotionStatus: passed ? "ELIGIBLE_FOR_SEPARATE_REVIEW" : "REJECTED",
            tokensProcessed: candidateMetrics.tokensProcessed,
            wallClockSeconds: ProcessInfo.processInfo.systemUptime - started,
            checkpoint: checkpoint,
            dataBinding: dataBinding
        )
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            var line = try encoder.encode(evidence)
            line.append(0x0A)
            if manager.fileExists(atPath: evidenceLedgerURL.path) {
                let handle = try FileHandle(forWritingTo: evidenceLedgerURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: line)
            } else {
                try line.write(to: evidenceLedgerURL, options: .atomic)
            }
        } catch {
            try? manager.removeItem(at: checkpointURL)
            throw error
        }
        return evidence
    }
}
