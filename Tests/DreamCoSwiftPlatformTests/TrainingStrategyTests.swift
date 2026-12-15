import XCTest
@testable import DreamCoSwiftPlatform

final class TrainingStrategyTests: XCTestCase {
    func testMetricImprovementRespectsDirection() throws {
        let baseline = try TrainingMetricResult(
            metricName: "perplexity", value: 3.0, direction: .minimize,
            suiteID: "text-v1", splitID: "holdout-v1", sampleCount: 10
        )
        let candidate = try TrainingMetricResult(
            metricName: "perplexity", value: 2.0, direction: .minimize,
            suiteID: "text-v1", splitID: "holdout-v1", sampleCount: 10
        )
        XCTAssertEqual(try candidate.improvement(over: baseline), 1.0, accuracy: 0.000001)

        let baselineAccuracy = try TrainingMetricResult(
            metricName: "accuracy", value: 0.7, direction: .maximize,
            suiteID: "classifier-v1", splitID: "holdout-v1", sampleCount: 10
        )
        let candidateAccuracy = try TrainingMetricResult(
            metricName: "accuracy", value: 0.8, direction: .maximize,
            suiteID: "classifier-v1", splitID: "holdout-v1", sampleCount: 10
        )
        XCTAssertEqual(try candidateAccuracy.improvement(over: baselineAccuracy), 0.1, accuracy: 0.000001)
    }

    func testMetricComparisonRejectsDifferentHoldoutIdentity() throws {
        let baseline = try TrainingMetricResult(
            metricName: "perplexity", value: 3.0, direction: .minimize,
            suiteID: "text-v1", splitID: "holdout-v1", sampleCount: 10
        )
        let candidate = try TrainingMetricResult(
            metricName: "perplexity", value: 2.0, direction: .minimize,
            suiteID: "text-v1", splitID: "other-holdout", sampleCount: 10
        )
        XCTAssertThrowsError(try candidate.improvement(over: baseline))
    }

    func testVerifiedSplitBindingRejectsRecordLeakageAndWrongDataset() throws {
        let binding = makeBinding()
        let training = [
            TrainingRecord(recordID: "shared", datasetID: "train-dataset-v1", splitID: "train-v1", text: "red blue")
        ]
        let leakedHoldout = [
            TrainingRecord(recordID: "shared", datasetID: "holdout-dataset-v1", splitID: "holdout-v1", text: "red green")
        ]
        XCTAssertThrowsError(try binding.validate(
            trainRecords: training, holdoutRecords: leakedHoldout, expectedHoldoutSplitID: "holdout-v1"
        ))

        let wrongTraining = [
            TrainingRecord(recordID: "train-1", datasetID: "wrong-dataset", splitID: "train-v1", text: "red blue")
        ]
        let holdout = [
            TrainingRecord(recordID: "holdout-1", datasetID: "holdout-dataset-v1", splitID: "holdout-v1", text: "red green")
        ]
        XCTAssertThrowsError(try binding.validate(
            trainRecords: wrongTraining, holdoutRecords: holdout, expectedHoldoutSplitID: "holdout-v1"
        ))
    }

    func testNGramMarkovStrategyTrainsEvaluatesAndExportsCheckpoint() throws {
        let strategy = try NGramMarkovStrategy(order: 2, alpha: 0.1)
        let records = [
            TrainingRecord(recordID: "train-1", datasetID: "train-dataset-v1", splitID: "train-v1", text: "red blue red"),
            TrainingRecord(recordID: "train-2", datasetID: "train-dataset-v1", splitID: "train-v1", text: "red blue green")
        ]
        let batch = try strategy.prepareData(records)
        let step = try strategy.trainStep(batch)
        XCTAssertEqual(step.tokensProcessed, 6)

        let holdout = [
            TrainingRecord(recordID: "holdout-1", datasetID: "holdout-dataset-v1", splitID: "holdout-v1", text: "red blue green")
        ]
        let metric = try strategy.evaluate(holdout, suiteID: "text-v1", splitID: "holdout-v1")
        XCTAssertEqual(metric.metricName, "perplexity")
        XCTAssertTrue(metric.value.isFinite)
        XCTAssertGreaterThan(metric.sampleCount, 0)

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("dreamco-ngram-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let checkpointURL = directory.appendingPathComponent("ngram.json")
        let manifest = try strategy.exportCheckpoint(to: checkpointURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: checkpointURL.path))
        XCTAssertEqual(manifest.byteCount, (try Data(contentsOf: checkpointURL)).count)
        XCTAssertEqual(manifest.sha256.count, 64)
    }

    func testCertificationRejectsCheckpointAndLedgerPathCollision() throws {
        let candidate = try NGramMarkovStrategy(order: 2, alpha: 0.1)
        let baseline = try NGramMarkovStrategy(order: 2, alpha: 0.1)
        let (training, holdout) = makeRecords()
        let binding = makeBinding()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("dreamco-cert-collision-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let sameURL = directory.appendingPathComponent("same.jsonl")

        XCTAssertThrowsError(try TrainingCertification.certify(
            candidate: candidate, baseline: baseline,
            trainRecords: training, holdoutRecords: holdout, dataBinding: binding,
            divisionTarget: "masterbot-001", suiteID: "text-v1", splitID: "holdout-v1",
            checkpointURL: sameURL, evidenceLedgerURL: sameURL
        ))
    }

    func testCertificationPublishesFreshCheckpointAndAuditableEvidence() throws {
        let candidate = try NGramMarkovStrategy(order: 2, alpha: 0.1)
        let baseline = try NGramMarkovStrategy(order: 2, alpha: 0.1)
        let (training, holdout) = makeRecords()
        let binding = makeBinding()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("dreamco-cert-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let checkpointURL = directory.appendingPathComponent("candidate.json")
        let ledgerURL = directory.appendingPathComponent("evidence.jsonl")

        let evidence = try TrainingCertification.certify(
            candidate: candidate, baseline: baseline,
            trainRecords: training, holdoutRecords: holdout, dataBinding: binding,
            divisionTarget: "masterbot-001", suiteID: "text-v1", splitID: "holdout-v1",
            checkpointURL: checkpointURL, evidenceLedgerURL: ledgerURL
        )
        XCTAssertFalse(evidence.passedGate, "An identical candidate must not claim an improvement.")
        XCTAssertEqual(evidence.promotionStatus, "REJECTED")
        XCTAssertTrue(FileManager.default.fileExists(atPath: checkpointURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: ledgerURL.path))
        XCTAssertEqual(evidence.checkpoint.sha256.count, 64)
        let ledger = try String(contentsOf: ledgerURL, encoding: .utf8)
        XCTAssertTrue(ledger.contains("higher_order_markov_ngram"))
    }

    private func makeRecords() -> ([TrainingRecord], [TrainingRecord]) {
        let training = [
            TrainingRecord(recordID: "train-1", datasetID: "train-dataset-v1", splitID: "train-v1", text: "red blue red"),
            TrainingRecord(recordID: "train-2", datasetID: "train-dataset-v1", splitID: "train-v1", text: "red blue green")
        ]
        let holdout = [
            TrainingRecord(recordID: "holdout-1", datasetID: "holdout-dataset-v1", splitID: "holdout-v1", text: "red blue green")
        ]
        return (training, holdout)
    }

    private func makeBinding() -> VerifiedDataSplitBinding {
        let hash = String(repeating: "a", count: 64)
        let training = VerifiedDatasetSplit(
            datasetID: "train-dataset-v1", manifestSHA256: hash,
            splitID: "train-v1", loaderSplitID: "train-v1",
            dataPlane: "licensed_training", licenseID: "MIT",
            rightsReceiptSHA256: hash, provenanceReceiptSHA256: hash, splitReceiptSHA256: hash,
            rightsVerified: true, provenanceVerified: true, splitHashVerified: true,
            isHoldout: false, trainingApproved: true
        )
        let holdout = VerifiedDatasetSplit(
            datasetID: "holdout-dataset-v1", manifestSHA256: hash,
            splitID: "holdout-v1", loaderSplitID: "holdout-v1",
            dataPlane: "evaluation_only_holdout", licenseID: "PUBLIC-DOMAIN",
            rightsReceiptSHA256: hash, provenanceReceiptSHA256: hash, splitReceiptSHA256: hash,
            rightsVerified: true, provenanceVerified: true, splitHashVerified: true,
            isHoldout: true, trainingApproved: false
        )
        return VerifiedDataSplitBinding(training: training, privateHoldout: holdout)
    }
}
