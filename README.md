# dreamco-swift-platform

Swift platform engineering for Apple applications, local compute preflight, and privacy-aware client runtimes in the DreamCo engineering network.

## Implemented package capabilities

- CryptoKit HMAC-SHA256 BuddyEnvelope signing and constant-time signature verification.
- Canonical JSON encoding and bounded payload validation.
- Repository-target binding and fail-closed envelope validation.
- Local compute preflight for verified device identity, RAM, disk, and accelerator requirements.
- Explicit approval boundary: preflight never starts execution, downloads model weights, or performs external side effects.
- Swift 4-Language Arena fixtures with compiled executable contract tests.

## Development

Requires Swift 5.9 or newer on macOS.

```bash
swift package resolve
swift build --configuration release
swift test
```

The CI workflow runs on macOS and compiles and tests both Arena submissions as real executables. Arena fixtures are deterministic, read only standard input, write machine-readable standard output, and do not require network access.

## Deliberate production boundaries

This package is a cryptographic contract and compute-preflight library. It is not yet a local model executor, sandbox entitlement manager, model downloader, or production deployment agent. Those capabilities require separately reviewed implementations, explicit authorization, platform-specific isolation tests, and evidence tied to the exact tested commit. A successful package test run alone does not certify the whole platform as production-ready.
