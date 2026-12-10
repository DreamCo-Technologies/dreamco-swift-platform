// VC-INDEX-001: deterministic three-dimensional cosine top-k indexer.
import Foundation

struct Entry { let id: String; let score: Double }
let input = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
let lines = input.split(whereSeparator: \.isNewline).map { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
guard lines.count >= 3, lines[0].count == 2,
      let dim = Int(lines[0][0]), let k = Int(lines[0][1]), dim == 3, k > 0,
      lines[1].count == 3 else { exit(2) }
guard let q0 = Double(lines[1][0]), let q1 = Double(lines[1][1]), let q2 = Double(lines[1][2]) else { exit(2) }
let query = [q0, q1, q2]
guard query.allSatisfy({ $0.isFinite }) else { exit(2) }
let qnorm = sqrt(query.reduce(0.0) { $0 + $1 * $1 })
var entries = [Entry]()
for fields in lines.dropFirst(2) {
    guard fields.count == 4,
          let x = Double(fields[1]), let y = Double(fields[2]), let z = Double(fields[3]) else { exit(2) }
    let vector = [x, y, z]
    guard vector.allSatisfy({ $0.isFinite }) else { exit(2) }
    let norm = sqrt(vector.reduce(0.0) { $0 + $1 * $1 })
    let dot = zip(query, vector).reduce(0.0) { $0 + $1.0 * $1.1 }
    let score = qnorm == 0.0 || norm == 0.0 ? 0.0 : dot / (qnorm * norm)
    entries.append(Entry(id: fields[0], score: score))
}
entries.sort { a, b in a.score == b.score ? a.id < b.id : a.score > b.score }
let result = entries.prefix(k).map { "{\"id\":\"\($0.id)\",\"score\":\(String(format: "%.6f", $0.score))}" }
print("[\(result.joined(separator: ","))]")
