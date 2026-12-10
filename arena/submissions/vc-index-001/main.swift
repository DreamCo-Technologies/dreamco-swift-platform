import Foundation

struct ResultRow {
    let id: String
    let score: Double
}

let input = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
let tokens = input.split(whereSeparator: { $0.isWhitespace }).map(String.init)
guard tokens.count >= 2,
      let dimension = Int(tokens[0]), let topK = Int(tokens[1]),
      dimension > 0, dimension <= 64, topK > 0 else {
    fatalError("invalid vector-index header")
}
var cursor = 2
guard tokens.count >= cursor + dimension else { fatalError("missing query vector") }
let query = tokens[cursor..<cursor + dimension].compactMap(Double.init)
guard query.count == dimension else { fatalError("invalid query vector") }
cursor += dimension
let queryNorm = sqrt(query.reduce(0.0) { $0 + $1 * $1 })
var rows: [ResultRow] = []
while cursor < tokens.count {
    let identifier = tokens[cursor]
    cursor += 1
    guard tokens.count >= cursor + dimension else { fatalError("truncated vector") }
    let vector = tokens[cursor..<cursor + dimension].compactMap(Double.init)
    guard vector.count == dimension else { fatalError("invalid vector") }
    cursor += dimension
    let dot = zip(query, vector).reduce(0.0) { $0 + $1.0 * $1.1 }
    let norm = sqrt(vector.reduce(0.0) { $0 + $1 * $1 })
    let score = (norm == 0.0 || queryNorm == 0.0) ? 0.0 : dot / (queryNorm * norm)
    rows.append(ResultRow(id: identifier, score: score))
}
rows.sort {
    if $0.score == $1.score { return $0.id < $1.id }
    return $0.score > $1.score
}
let output: [[String: Any]] = rows.prefix(topK).map { row in
    ["id": row.id, "score": (row.score * 1_000_000).rounded() / 1_000_000]
}
let data = try JSONSerialization.data(withJSONObject: output, options: [.sortedKeys])
print(String(data: data, encoding: .utf8)!)
