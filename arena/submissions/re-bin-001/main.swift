// RE-BIN-001: strict Swift binary telemetry frame decoder.
import Foundation

let input = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
let compact = input.filter { !$0.isWhitespace }
guard compact.count == 12 else { exit(2) }
var bytes = [UInt8]()
var cursor = compact.startIndex
for _ in 0..<6 {
    let next = compact.index(cursor, offsetBy: 2)
    guard let byte = UInt8(compact[cursor..<next], radix: 16) else { exit(2) }
    bytes.append(byte)
    cursor = next
}
guard bytes[0] == 0x44 && bytes[1] == 0x43 else { exit(2) }
let payloadLength = (UInt16(bytes[4]) << 8) | UInt16(bytes[5])
print("{\"magic\":\"DC\",\"division_id\":\(bytes[2]),\"status\":\(bytes[3]),\"payload_len\":\(payloadLength)}")
