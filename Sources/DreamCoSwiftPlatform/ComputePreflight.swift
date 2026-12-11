import Foundation

public struct LocalDeviceProfile: Equatable {
    public let deviceID: String
    /// Set true only after an independent trusted device-verification step.
    /// A successful local OS probe is an observation, not attestation.
    public let verified: Bool
    public let availableRAMBytes: UInt64
    public let availableDiskBytes: UInt64
    public let accelerators: Set<String>
    public let lowPowerModeActive: Bool

    public init(deviceID: String, verified: Bool, availableRAMBytes: UInt64, availableDiskBytes: UInt64, accelerators: Set<String> = [], lowPowerModeActive: Bool = false) {
        self.deviceID = deviceID
        self.verified = verified
        self.availableRAMBytes = availableRAMBytes
        self.availableDiskBytes = availableDiskBytes
        self.accelerators = accelerators
        self.lowPowerModeActive = lowPowerModeActive
    }
}

public struct ModelRequirements: Equatable {
    public let minimumRAMBytes: UInt64
    public let minimumDiskBytes: UInt64
    public let requiredAccelerator: String?
    public let remoteDownloadRequested: Bool

    public init(minimumRAMBytes: UInt64, minimumDiskBytes: UInt64, requiredAccelerator: String? = nil, remoteDownloadRequested: Bool = false) {
        self.minimumRAMBytes = minimumRAMBytes
        self.minimumDiskBytes = minimumDiskBytes
        self.requiredAccelerator = requiredAccelerator
        self.remoteDownloadRequested = remoteDownloadRequested
    }
}

public struct ComputePreflightResult: Equatable {
    public let status: String
    public let deviceID: String?
    public let reason: String
    public let executionStarted: Bool = false
    public let requiresHumanApproval: Bool = true
}

public func preflight(device: LocalDeviceProfile, requirements: ModelRequirements) -> ComputePreflightResult {
    guard !device.deviceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        return .init(status: "BLOCKED_INVALID_DEVICE_PROFILE", deviceID: nil, reason: "A verified device must have a non-empty device identifier.")
    }
    guard device.verified else {
        return .init(status: "BLOCKED_UNVERIFIED_DEVICE", deviceID: nil, reason: "Device capabilities are not independently verified.")
    }
    guard !device.lowPowerModeActive else {
        return .init(status: "BLOCKED_LOW_POWER_MODE", deviceID: nil, reason: "Low Power Mode is active; defer this workload until the device is in an approved power state.")
    }
    guard requirements.minimumRAMBytes > 0, requirements.minimumDiskBytes > 0 else {
        return .init(status: "BLOCKED_INVALID_REQUIREMENTS", deviceID: nil, reason: "RAM and disk requirements must both be greater than zero.")
    }
    if let accelerator = requirements.requiredAccelerator,
       accelerator.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return .init(status: "BLOCKED_INVALID_REQUIREMENTS", deviceID: nil, reason: "A required accelerator name cannot be empty.")
    }
    guard device.availableRAMBytes >= requirements.minimumRAMBytes else {
        return .init(status: "BLOCKED_INSUFFICIENT_RAM", deviceID: nil, reason: "Available RAM is below the model requirement.")
    }
    guard device.availableDiskBytes >= requirements.minimumDiskBytes else {
        return .init(status: "BLOCKED_INSUFFICIENT_DISK", deviceID: nil, reason: "Available disk is below the model requirement.")
    }
    if let accelerator = requirements.requiredAccelerator, !device.accelerators.contains(accelerator) {
        return .init(status: "BLOCKED_ACCELERATOR_UNAVAILABLE", deviceID: nil, reason: "Required accelerator is unavailable.")
    }
    guard !requirements.remoteDownloadRequested else {
        return .init(status: "BLOCKED_REMOTE_DOWNLOAD_APPROVAL", deviceID: nil, reason: "Remote downloads require a separate explicit approval flow.")
    }
    return .init(status: "READY_FOR_APPROVAL", deviceID: device.deviceID, reason: "Independently verified local device meets the declared preflight requirements.")
}

/// Converts a live OS observation into a preflight profile without promoting
/// that observation to a trusted device attestation.
public extension LocalDeviceProfile {
    init(snapshot: DeviceProbeSnapshot) {
        self.init(
            deviceID: snapshot.deviceID,
            verified: false,
            availableRAMBytes: snapshot.availableRAMBytes,
            availableDiskBytes: snapshot.availableDiskBytes,
            accelerators: snapshot.accelerators,
            lowPowerModeActive: snapshot.lowPowerModeActive
        )
    }
}
