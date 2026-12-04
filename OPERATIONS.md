# Operations

## Purpose
Apple platform capability and resource-safety adapters.

## Local validation
Run the language toolchain's standard test command:
swift test.

## Runtime and safety boundaries
- This repository is a domain specialist, not the central Buddy orchestrator.
- Buddy should discover capabilities from `dreamco-repo.json` and call a reviewed adapter.
- No credentials are required for local development or CI.
- CI is validation-only. It must not deploy, publish, operate hardware, or launch model training.
- Hardware, GPU, production cloud, and external API integrations remain disabled until explicitly configured and tested.
- Changes to public capability contracts require tests and a versioned manifest update.

## Release checklist
1. All CI checks pass on the pull request.
2. Domain owner reviews safety assumptions and API compatibility.
3. A tagged version is created only after review.
4. The central Dreamcobots registry is updated to the reviewed commit SHA.


## Buddy capability manifest

`.dreamco/capability.json` declares the local Swift resource-admission gate. It only evaluates a supplied device snapshot; it does not start background work, alter device settings, or perform central Buddy dispatch.
