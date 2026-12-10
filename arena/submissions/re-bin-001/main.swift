import Foundation

let raw = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
let hex = raw.trimmingCharacters(in: .whitespacesAndNewlines)
guard hex.utf8.count == 12 else { fatalError("expected twelve hexadecimal characters") }
var bytes: [UInt8] = []
var index = hex.startIndex
for _ in 0..<6 {
    let next = hex.index(index, offsetBy: 2)
    guard let value = UInt8(hex[index..<next], radix: 16) else { fatalError("invalid hex") }
    bytes.append(value)
    index = next
}
guard bytes[0] == 0x44 && bytes[1] == 0x43 else { fatalError("invalid magic") }
let payloadLength = (UInt16(bytes[4]) << 8) | UInt16(bytes[5])
print("{\"magic\":\"DC\",\"division_id\":\(bytes[2]),\"status\":\(bytes[3]),\"payload_len\":\(payloadLength)}")
