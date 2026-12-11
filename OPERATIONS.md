# Operations

## Purpose

This repository owns Swift and Apple-platform domain capabilities. Dreamcobots remains the sole Buddy orchestrator; this repository is a specialist library, not a second scheduler or orchestration service.

## Local validation

Run on macOS with Swift 5.9 or newer:

```bash
swift package resolve
swift build --configuration release
swift test
swiftc -O arena/submissions/vc-log-001/main.swift -o /tmp/vc-log-001
python3 tests/test_vc_log_submission.py /tmp/vc-log-001
```

## Runtime and safety boundaries

- CI is validation-only. It must not deploy, publish, operate hardware, or launch model training.
- DeviceProbe performs read-only OS queries. Its output is observation, not hardware attestation or a unique device identity.
- A DeviceProbe snapshot must not be promoted to `LocalDeviceProfile.verified`; independent trusted verification is required.
- Compute preflight is advisory admission control and always requires human approval. It does not start work.
- No credentials are required for local development or CI. Never commit keys, tokens, device identifiers that are personal, or production secrets.
- Model execution, sandbox entitlements, model downloads, external APIs, and production writes remain unavailable until separately implemented, threat-modeled, and tested.
- Signed mission consumers must add durable replay protection, key rotation, and secure key storage before accepting production tasks.
- Changes to public capability contracts require tests and a versioned manifest update.

## Release checklist

1. All CI checks pass on the exact pull-request head.
2. Domain owner reviews safety assumptions and API compatibility.
3. Security and integration tests pass in the intended runtime environment.
4. The approved immutable commit SHA is recorded in the central Dreamcobots registry.
5. A tagged version is created only after review and explicit release approval.

## Buddy integration

`.dreamco/capability.json`, `dreamco-repo.json`, and `contracts/buddy-integration.json` describe discoverable capabilities and the current integration boundary. Discovery is read-only. No executable Buddy adapter is claimed.
