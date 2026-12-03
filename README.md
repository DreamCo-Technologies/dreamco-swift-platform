# dreamco-swift-platform

Swift platform engineering for Apple applications, local compute, and privacy-aware client runtimes in the DreamCo engineering network.

## Working vertical slice

This Swift Package provides CryptoKit-backed, repository-bound BuddyEnvelope HMAC signing/verification and a local model compute preflight that checks verified device status, RAM, disk, and accelerator requirements. It never downloads weights or launches inference.

## Development

```bash
swift test
```

The library is a preflight/contract layer. Apple device-specific deployment, sandbox entitlements, model loading, and performance benchmarking remain separate evidence gates.
