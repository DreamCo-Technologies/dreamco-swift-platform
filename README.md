# dreamco-swift-platform

Swift platform engineering for Apple applications, local compute preflight, and privacy-aware client runtimes in the DreamCo engineering network.

**Shared architecture:** [Dreamcobots upstream and cross-language Arena integration](docs/DREAMCOBOTS_UPSTREAM_INTEGRATION.md). Dreamcobots owns shared Buddy contracts, challenge definitions, evidence policy, and task-selection rules; this repository owns native Swift implementations and Apple-platform capabilities.

## Implemented package capabilities

- CryptoKit HMAC-SHA256 BuddyEnvelope signing and constant-time signature verification.
- Canonical JSON encoding, bounded payload validation, and repository-target binding.
- Local compute preflight for device identity, RAM, disk, and accelerator requirements.
- Read-only local resource observation for RAM, disk, architecture, Metal availability, and Low Power Mode where supported.
- Workload admission blocks Low Power Mode and requires independent device verification before returning READY_FOR_APPROVAL.
- Explicit trust boundary: OS observations are not hardware attestation and cannot independently authorize work.
- Explicit approval boundary: preflight never starts execution, downloads model weights, or performs external side effects.
- Swift Arena submissions for RE-BIN-001, VC-INDEX-001, and VC-LOG-001 with executable contract tests.

## Development

Requires Swift 5.9 or newer on macOS.

```bash
swift package resolve
swift build --configuration release
swift test
```

The macOS CI workflow builds the package and compiles/executes the Swift Arena fixtures. VC-LOG-001 additionally runs a Python fixture and boundary-test harness. Arena fixtures are deterministic, read standard input, write machine-readable standard output, and do not require network access.

## Deliberate production boundaries

This package is a cryptographic contract, read-only device-observation, and compute-preflight library. It is not yet a local model executor, sandbox entitlement manager, model downloader, or production deployment agent. A local OS probe reports observations; it does not attest device identity. The `verified` input to preflight must come from a separate trusted verification mechanism, not from the probe.

Those capabilities require separately reviewed implementations, explicit authorization, platform-specific isolation tests, durable replay protection, and evidence tied to the exact tested commit. A successful package test run alone does not certify the whole platform as production-ready or prove Buddy integration.
