import Foundation
import CryptoKit

private struct NGramContext: Hashable {
    let tokens: [String]
}

private struct NGramCountRow: Codable {
    let context: [String]
    let nextTokenCounts: [String: Int]
}

private struct NGramCheckpoint: Codable {
    let schema: String
    let strategyID: String
    let order: Int
    let alpha: Double
    let vocabulary: [String]
    let counts: [NGramCountRow]
}

private final class NGramMarkovModel {
    let order: Int
    let alpha: Double
    private(set) var vocabulary: Set<String> = ["<unk>", "</s>"]
    private var counts: [NGramContext: [String: Int]] = [:]
    private(set) var isTrained = false

    init(order: Int, alpha: Double) {
        self.order = order
        self.alpha = alpha
    }

    func fit(_ sequences: [[String]]) throws -> Int {
        guard !sequences.isEmpty else {
            throw TrainingStrategyError.invalidConfiguration("At least one training sequence is required.")
        }
        vocabulary = ["<unk>", "</s>"]
        counts = [:]
        var tokenCount = 0
        for sequence in sequences {
            vocabulary.formUnion(sequence)
            tokenCount += sequence.count
        }
        for sequence in sequences {
            let padded = Array(repeating: "<s>", count: order - 1) + sequence + ["</s>"]
            if padded.count <= order - 1 { continue }
            for index in (order - 1)..<padded.count {
                let start = max(0, index - order + 1)
                let context = NGramContext(tokens: Array(padded[start..<index]))
                let nextToken = padded[index]
                counts[context, default: [:]][nextToken, default: 0] += 1
            }
        }
        isTrained = true
        return tokenCount
    }

    func perplexity(_ sequences: [[String]]) throws -> (value: Double, sampleCount: Int) {
        guard isTrained, !sequences.isEmpty else {
            throw TrainingStrategyError.invalidConfiguration("A trained model and non-empty evaluation sequences are required.")
        }
        var negativeLogLikelihood = 0.0
        var sampleCount = 0
        for sequence in sequences {
            let padded = Array(repeating: "<s>", count: order - 1) + sequence + ["</s>"]
            if padded.count <= order - 1 { continue }
            for index in (order - 1)..<padded.count {
                let start = max(0, index - order + 1)
                let context = Array(padded[start..<index])
                let probability = tokenProbability(padded[index], context: context)
                guard probability.isFinite, probability > 0 else {
                    throw TrainingStrategyError.invalidConfiguration("The Markov model produced an invalid token probability.")
                }
                negativeLogLikelihood -= log(probability)
                sampleCount += 1
            }
        }
        guard sampleCount > 0 else {
            throw TrainingStrategyError.invalidConfiguration("Evaluation contains no scoreable tokens.")
        }
        let result = exp(negativeLogLikelihood / Double(sampleCount))
        guard result.isFinite else {
            throw TrainingStrategyError.invalidConfiguration("Perplexity is not finite.")
        }
        return (result, sampleCount)
    }

    func checkpointRows() -> [NGramCountRow] {
        counts.map { key, value in
            NGramCountRow(context: key.tokens, nextTokenCounts: value)
        }.sorted {
            $0.context.joined(separator: "\u{1f}") < $1.context.joined(separator: "\u{1f}")
        }
    }

    func sortedVocabulary() -> [String] {
        vocabulary.sorted()
    }

    private func tokenProbability(_ token: String, context: [String]) -> Double {
        let normalizedContext = order > 1 ? Array(context.suffix(order - 1)) : []
        let normalizedToken = vocabulary.contains(token) ? token : "<unk>"
        let row = counts[NGramContext(tokens: normalizedContext)] ?? [:]
        let total = row.values.reduce(0, +)
        let denominator = Double(total) + alpha * Double(vocabulary.count)
        return (Double(row[normalizedToken, default: 0]) + alpha) / denominator
    }
}

public final class NGramMarkovStrategy: TrainingStrategy {
    public typealias PreparedBatch = [[String]]

    public let strategyID: String
    public let collegeID: String
    public let order: Int
    public let alpha: Double
    private let model: NGramMarkovModel

    public init(order: Int = 3, alpha: Double = 0.1,
                strategyID: String = "higher_order_markov_ngram",
                collegeID: String = "college_0_statistical") throws {
        guard order > 0, alpha.isFinite, alpha > 0,
              !strategyID.isEmpty, collegeID == "college_0_statistical" else {
            throw TrainingStrategyError.invalidConfiguration("N-gram order, smoothing alpha, strategy ID, or college ID is invalid.")
        }
        self.order = order
        self.alpha = alpha
        self.strategyID = strategyID
        self.collegeID = collegeID
        self.model = NGramMarkovModel(order: order, alpha: alpha)
    }

    public func prepareData(_ records: [TrainingRecord]) throws -> [[String]] {
        guard !records.isEmpty else {
            throw TrainingStrategyError.invalidConfiguration("Training records cannot be empty.")
        }
        return records.map { record in
            record.text.split(whereSeparator: \.isWhitespace).map(String.init)
        }
    }

    public func trainStep(_ batch: [[String]]) throws -> TrainingStepMetrics {
        let tokensProcessed = try model.fit(batch)
        return try TrainingStepMetrics(tokensProcessed: tokensProcessed,
                                       values: ["training_sequences": Double(batch.count)])
    }

    public func evaluate(_ holdoutRecords: [TrainingRecord], suiteID: String,
                         splitID: String) throws -> TrainingMetricResult {
        let sequences = try prepareData(holdoutRecords)
        let result = try model.perplexity(sequences)
        return try TrainingMetricResult(
            metricName: "perplexity",
            value: result.value,
            direction: .minimize,
            suiteID: suiteID,
            splitID: splitID,
            sampleCount: result.sampleCount
        )
    }

    public func exportCheckpoint(to stagingURL: URL) throws -> TrainingCheckpointManifest {
        guard model.isTrained else {
            throw TrainingStrategyError.invalidCheckpoint("Cannot export an untrained Markov model.")
        }
        let checkpoint = NGramCheckpoint(
            schema: "dreamco.ngram_markov_checkpoint.v1",
            strategyID: strategyID,
            order: order,
            alpha: alpha,
            vocabulary: model.sortedVocabulary(),
            counts: model.checkpointRows()
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(checkpoint)
        try data.write(to: stagingURL, options: .atomic)
        return try TrainingCheckpointManifest(strategyID: strategyID, artifactURL: stagingURL, data: data)
    }
}
