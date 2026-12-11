// VC-LOG-001: deterministic JSONL event normalizer.
import Foundation

struct EventRecord {
    let eventID: String
    let timestamp: String
    let fields: [String: Any]
}

let trimSet = CharacterSet(charactersIn: " \t\r\n\u{000B}\u{000C}")

func asciiTrim(_ value: String) -> String {
    value.trimmingCharacters(in: trimSet)
}

func isASCII(_ value: String) -> Bool {
    value.unicodeScalars.allSatisfy { $0.isASCII && $0.value >= 0x20 && $0.value != 0x7f }
}

func isScalar(_ value: Any) -> Bool {
    if value is String || value is NSNull { return true }
    guard let number = value as? NSNumber else { return false }
    return number.doubleValue.isFinite && abs(number.doubleValue) <= 9_007_199_254_740_991
}

func normalize(_ lines: [String]) -> [String: Any] {
    var accepted: [String: EventRecord] = [:]
    var malformed = [[String: Any]]()
    var validCount = 0

    for (index, line) in lines.enumerated() {
        let lineNumber = index + 1
        if line.utf8.count > 65_536 {
            malformed.append(["line": lineNumber, "error": "line_exceeds_size_limit"])
            continue
        }
        guard let data = line.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            malformed.append(["line": lineNumber, "error": "invalid_json"])
            continue
        }
        guard let object = parsed as? [String: Any] else {
            malformed.append(["line": lineNumber, "error": "record_must_be_object"])
            continue
        }

        var fields = [String: Any]()
        var invalidOptional = false
        var normalizedKeys = Set<String>()
        for (key, value) in object {
            let normalizedKey = asciiTrim(key)
            if normalizedKey.isEmpty { continue }
            guard normalizedKeys.insert(normalizedKey).inserted else {
                invalidOptional = true
                break
            }
            if !isScalar(value) {
                invalidOptional = true
                break
            }
            fields[normalizedKey] = value
        }
        if invalidOptional {
            malformed.append(["line": lineNumber, "error": "optional_fields_must_be_scalar_or_keys_unique_after_trim"])
            continue
        }

        guard let rawID = fields["event_id"] as? String,
              let rawTimestamp = fields["timestamp"] as? String,
              let rawType = fields["event_type"] as? String else {
            malformed.append(["line": lineNumber, "error": "required_fields_must_be_nonempty_ascii_strings"])
            continue
        }
        let eventID = asciiTrim(rawID)
        let timestamp = asciiTrim(rawTimestamp)
        let eventType = asciiTrim(rawType).lowercased()
        guard !eventID.isEmpty, !timestamp.isEmpty, !eventType.isEmpty,
              isASCII(eventID), isASCII(timestamp), isASCII(eventType) else {
            malformed.append(["line": lineNumber, "error": "required_fields_must_be_nonempty_ascii_strings"])
            continue
        }

        fields["event_id"] = eventID
        fields["timestamp"] = timestamp
        fields["event_type"] = eventType
        validCount += 1
        if let previous = accepted[eventID], timestamp <= previous.timestamp {
            continue
        }
        accepted[eventID] = EventRecord(eventID: eventID, timestamp: timestamp, fields: fields)
    }

    let records = accepted.values.sorted {
        $0.timestamp == $1.timestamp ? $0.eventID < $1.eventID : $0.timestamp < $1.timestamp
    }.map { $0.fields }
    return [
        "records": records,
        "malformed": malformed,
        "duplicate_ids_resolved": validCount - records.count
    ]
}

let maxTotalInputBytes = 1_048_576
let maxInputLines = 16_384
func readBoundedInput() -> String? {
    var data = Data()
    var lineBytes = 0
    var lineCount = 1
    while true {
        let chunk = FileHandle.standardInput.readData(ofLength: 4096)
        if chunk.isEmpty { break }
        for byte in chunk {
            if data.count >= maxTotalInputBytes { return nil }
            if byte == 0x0a {
                lineBytes = 0
                lineCount += 1
                if lineCount > maxInputLines { return nil }
            } else {
                lineBytes += 1
                if lineBytes > 65_536 { return nil }
            }
            data.append(byte)
        }
    }
    return String(data: data, encoding: .utf8)
}
guard let input = readBoundedInput() else { exit(2) }
var lines = input.components(separatedBy: "\n")
if input.hasSuffix("\n") { lines.removeLast() }
let output = normalize(lines)
guard let outputData = try? JSONSerialization.data(withJSONObject: output, options: [.sortedKeys]),
      let outputText = String(data: outputData, encoding: .utf8) else { exit(2) }
print(outputText)
