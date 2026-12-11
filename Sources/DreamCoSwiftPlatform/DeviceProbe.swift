import Foundation
#if canImport(Darwin)
import Darwin
#endif
#if canImport(Glibc)
import Glibc
#endif
#if canImport(Metal)
import Metal
#endif

/// Snapshot of read-only operating-system resource observations.
/// A valid snapshot is not proof of device identity or hardware attestation.
public struct DeviceProbeSnapshot: Equatable {
    public let deviceID: String
    public let architecture: String
    public let totalRAMBytes: UInt64
    public let availableRAMBytes: UInt64
    public let availableDiskBytes: UInt64
    public let accelerators: Set<String>
    public let capturedAt: String
    public let verificationLevel: String
    public let lowPowerModeActive: Bool

    public var isUsableObservation: Bool {
        totalRAMBytes > 0 && availableRAMBytes > 0 && availableDiskBytes > 0
    }
}

public enum DeviceProbeError: Error, Equatable {
    case memoryMeasurementUnavailable
    case diskMeasurementUnavailable
}

/// Read-only local hardware/resource observation. This is not hardware attestation.
public enum DeviceProbe {
    public static func capture(at directory: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)) throws -> DeviceProbeSnapshot {
        let totalRAM = ProcessInfo.processInfo.physicalMemory
        guard totalRAM > 0, let availableRAM = availableMemoryBytes(), availableRAM > 0 else {
            throw DeviceProbeError.memoryMeasurementUnavailable
        }
        let attributes = try FileManager.default.attributesOfFileSystem(forPath: directory.path)
        guard let diskNumber = attributes[.systemFreeSize] as? NSNumber, diskNumber.uint64Value > 0 else {
            throw DeviceProbeError.diskMeasurementUnavailable
        }
        let model = hardwareModel()
        let arch = architecture()
        var accelerators = Set<String>()
        #if canImport(Metal)
        if let device = MTLCreateSystemDefaultDevice() {
            accelerators.insert("metal")
            accelerators.insert("metal:\(device.name)")
        }
        #endif
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return DeviceProbeSnapshot(
            deviceID: "local:\(model):\(arch)",
            architecture: arch,
            totalRAMBytes: totalRAM,
            availableRAMBytes: availableRAM,
            availableDiskBytes: diskNumber.uint64Value,
            accelerators: accelerators,
            capturedAt: formatter.string(from: Date()),
            verificationLevel: "local_os_observation_not_hardware_attestation",
            lowPowerModeActive: lowPowerModeActive()
        )
    }

    private static func lowPowerModeActive() -> Bool {
        #if os(macOS) || os(iOS)
        if #available(macOS 12.0, iOS 9.0, *) {
            return ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        #endif
        return false
    }

    private static func architecture() -> String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #elseif arch(arm)
        return "arm"
        #else
        return "unknown"
        #endif
    }

    private static func hardwareModel() -> String {
        #if os(macOS)
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 1 else { return "macOS" }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &bytes, &size, nil, 0) == 0 else { return "macOS" }
        return String(cString: bytes)
        #elseif os(Linux)
        return "linux"
        #else
        return ProcessInfo.processInfo.operatingSystemVersionString
        #endif
    }

    private static func availableMemoryBytes() -> UInt64? {
        #if os(macOS)
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pages = UInt64(statistics.free_count) + UInt64(statistics.inactive_count) + UInt64(statistics.speculative_count)
        return pages * UInt64(vm_page_size)
        #elseif os(Linux)
        guard let contents = try? String(contentsOfFile: "/proc/meminfo", encoding: .utf8) else { return nil }
        for line in contents.split(separator: "\n") where line.hasPrefix("MemAvailable:") {
            let fields = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard fields.count >= 2, let kibibytes = UInt64(fields[1]) else { return nil }
            return kibibytes * 1024
        }
        return nil
        #else
        return nil
        #endif
    }
}
