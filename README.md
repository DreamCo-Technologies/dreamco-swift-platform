# dreamco-swift-platform

Swift platform engineering for Apple applications, local compute, and privacy-aware client runtimes in the DreamCo engineering network.

## Working vertical slice

This Swift Package provides CryptoKit-backed, repository-bound BuddyEnvelope HMAC signing/verification and a local model compute preflight that checks verified device status, RAM, disk, and accelerator requirements. It never downloads weights or launches inference.

## Development

```bash
swift test
```

The library is a preflight/contract layer. Apple device-specific deployment, sandbox entitlements, model loading, and performance benchmarking remain separate evidence gates.


## Local hardware preflight

`DeviceProbe.capture()` reads the local OS memory, disk, architecture, and available Metal device information where supported. It does not download models, execute workloads, change power settings, or contact a service. The resulting snapshot is an OS observation, not hardware attestation. Feed it to `LocalDeviceProfile(snapshot:)` and `preflight` to determine whether a declared workload is eligible for human approval; preflight never starts execution.
