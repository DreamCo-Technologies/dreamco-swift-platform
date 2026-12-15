// VC-LOG-001: deterministic JSONL event normalizer.
import Foundation

struct EventRecord {
    let eventID: String
    let timestamp: String
    let canonicalJSON: String
    let fields: [String: Any]
}

let trimSet = CharacterSet(charactersIn: " \t\r\n\u{000B}\u{000C}")

func asciiTrim(_ value: String) -> String {
    value.trimmingCharacters(in: trimSet)
}

func isASCII(_ value: String) -> Bool {
    value.unicodeScalars.allSatisfy { $0.isASCII && $0.value >= 0x20 && $0.value != 0x7f }
}

func isCanonicalTimestamp(_ value: String) -> Bool {
    let bytes = Array(value.utf8)
    guard bytes.count == 27 else { return false }
    let separators: [Int: UInt8] = [4: 45, 7: 45, 10: 84, 13: 58, 16: 58, 19: 46, 26: 90]
    for index in bytes.indices {
        if let expected = separators[index] {
            if bytes[index] != expected { return false }
        } else if bytes[index] < 48 || bytes[index] > 57 {
            return false
        }
    }
    func number(_ start: Int, _ count: Int) -> Int {
        bytes[start..<(start + count)].reduce(0) { $0 * 10 + Int($1 - 48) }
    }
    let year = number(0, 4)
    let month = number(5, 2)
    let day = number(8, 2)
    let hour = number(11, 2)
    let minute = number(14, 2)
    let second = number(17, 2)
    guard year >= 1, month >= 1, month <= 12, hour <= 23, minute <= 59, second <= 59 else {
        return false
    }
    let leapYear = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
    let monthDays = [31, leapYear ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    return day >= 1 && day <= monthDays[month - 1]
}

func isScalar(_ value: Any) -> Bool {
    if value is String || value is NSNull { return true }
    guard let number = value as? NSNumber else { return false }
    return number.doubleValue.isFinite && abs(number.doubleValue) <= 9_007_199_254_740_991
}

func canonicalJSONString(_ fields: [String: Any]) -> String? {
    guard let data = try? JSONSerialization.data(
        withJSONObject: fields,
        options: [.sortedKeys, .fragmentsAllowed]
    ) else {
        return nil
    }
    return String(data: data, encoding: .utf8)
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
            malformed.append(["line": lineNumber, "error": "optional_fields_must_be_scalar"])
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

        guard isCanonicalTimestamp(timestamp) else {
            malformed.append(["line": lineNumber, "error": "timestamp_must_be_canonical_utc_microseconds"])
            continue
        }

        fields["event_id"] = eventID
        fields["timestamp"] = timestamp
        fields["event_type"] = eventType
        guard let canonicalJSON = canonicalJSONString(fields) else {
            malformed.append(["line": lineNumber, "error": "canonical_serialization_failed"])
            continue
        }
        validCount += 1
        if let previous = accepted[eventID] {
            if timestamp < previous.timestamp {
                continue
            }
            if timestamp == previous.timestamp
                && !previous.canonicalJSON.utf8.lexicographicallyPrecedes(canonicalJSON.utf8) {
                continue
            }
        }
        accepted[eventID] = EventRecord(
            eventID: eventID,
            timestamp: timestamp,
            canonicalJSON: canonicalJSON,
            fields: fields
        )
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

let maxTotalInputBytes = 16_777_216
let maxInputLines = 100_000
func readBoundedInput() -> String? {
    var data = Data()
    var lineBytes = 0
    var lineCount = 0
    var hasPendingLine = false
    while true {
        let chunk = FileHandle.standardInput.readData(ofLength: 4096)
        if chunk.isEmpty { break }
        for byte in chunk {
            if data.count >= maxTotalInputBytes { return nil }
            if byte == 0x0a {
                lineBytes = 0
                lineCount += 1
                hasPendingLine = false
                if lineCount > maxInputLines { return nil }
            } else {
                hasPendingLine = true
                lineBytes += 1
                if lineBytes > 65_536 { return nil }
            }
            data.append(byte)
        }
    }
    if hasPendingLine {
        lineCount += 1
        if lineCount > maxInputLines { return nil }
    }
    return String(data: data, encoding: .utf8)
}
guard let input = readBoundedInput() else { exit(2) }
var lines = input.isEmpty ? [] : input.components(separatedBy: "\n")
if input.hasSuffix("\n") && !lines.isEmpty { lines.removeLast() }
let output = normalize(lines)
guard let outputData = try? JSONSerialization.data(withJSONObject: output, options: [.sortedKeys]),
      let outputText = String(data: outputData, encoding: .utf8) else { exit(2) }
print(outputText)
