import Foundation

public struct DeviceSnapshot: Equatable {
    public let availableMemoryMB: Int
    public let freeDiskGB: Int
    public let isLowPowerMode: Bool
    public init(availableMemoryMB: Int, freeDiskGB: Int, isLowPowerMode: Bool) {
        self.availableMemoryMB = availableMemoryMB
        self.freeDiskGB = freeDiskGB
        self.isLowPowerMode = isLowPowerMode
    }
}
public enum WorkloadDecision: Equatable { case allow, deferWork(reason: String) }
public enum CapabilityGate {
    public static func evaluate(_ device: DeviceSnapshot, minimumMemoryMB: Int = 1024,
                                minimumFreeDiskGB: Int = 2) -> WorkloadDecision {
        guard device.availableMemoryMB >= minimumMemoryMB else {
            return .deferWork(reason: "insufficient available memory")
        }
        guard device.freeDiskGB >= minimumFreeDiskGB else {
            return .deferWork(reason: "insufficient free disk")
        }
        guard !device.isLowPowerMode else {
            return .deferWork(reason: "low power mode is active")
        }
        return .allow
    }
}
public func dreamcoHealthcheck() -> String { "ok" }
