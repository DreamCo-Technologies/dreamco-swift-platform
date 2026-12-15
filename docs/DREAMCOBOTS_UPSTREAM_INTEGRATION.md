# Dreamcobots upstream and cross-language Arena integration

## Purpose

This repository is the native Swift implementation lane in the DreamCo engineering network. It must stay a first-class implementation, not become a copy of the Python monorepo. Dreamcobots remains the canonical owner of shared Buddy identity, task taxonomy, challenge definitions, evidence policy, training governance, and cross-language selection contracts. Swift owns its native package, Apple-platform integrations, Swift-specific tests, and Swift Arena implementations.

## Reviewed upstream snapshot

- Canonical repository: https://github.com/DreamCo-Technologies/Dreamcobots
- Canonical branch: `main`
- Reviewed upstream source snapshot: `69ac5a3b913eaec9e205d28a71f49352582f9d5d`
- Canonical Arena catalog: `config/language_arena/challenges.json`
- Catalog blob at review time: `0e88dced831c663224937cdff790ee463777b994`
- Shared teacher/provider policy: `config/language_arena/teacher-provider-policy.json`
- Provider-policy blob at review time: `cfe996b92b42f08ae65fe5012de82ef305bac33b`

These SHAs are audit references, not permanent pins. A sync must inspect the current upstream main and record the exact commit used for each review or implementation. Do not silently follow a moving branch during a benchmark run.

## Ownership boundaries

| Area | Canonical owner | Swift repository responsibility |
|---|---|---|
| Buddy identity, shared envelopes, capability and task contracts | Dreamcobots | Implement the shared contract natively; preserve interoperable vectors and fail-closed validation |
| Challenge IDs, input/output schemas, scoring rules and promotion policy | Dreamcobots | Implement Swift adapters and fixtures against the same versioned challenge contract |
| Swift package, Apple APIs, CoreML/Metal/device observations | dreamco-swift-platform | Own and maintain native implementation and platform tests |
| Cross-language results and routing policy | Dreamcobots | Emit reproducible Swift evidence; never self-award routing preference |
| User data, local device permissions and approvals | Shared governance contract | Keep local observations read-only and require independent authorization before side effects |

## Non-destructive synchronization rules

1. Keep the Swift package, application-facing APIs, Apple platform code, tests, workflows, and Swift-specific documentation.
2. Import only shared contracts or requirements that are missing. Do not copy Python modules, C/Rust source trees, generated monorepo inventories, or unrelated web/backend assets into this repository.
3. Compare by semantic responsibility, schema/version, and behavior—not filename alone. Same-named files are not automatically duplicates.
4. If two files implement the same contract, keep the Swift-native implementation and add shared conformance fixtures. If behavior differs, preserve both implementations until the difference is explained and tested.
5. Never delete or overwrite a unique Swift file during synchronization. Record removals/renames as explicit reviewed migrations with history preserved.
6. All upstream synchronization happens on a feature branch and is proposed by pull request. Do not commit directly to `main`.
7. Record source repository, exact source commit, source path, destination path, license/provenance, and validation evidence for imported material.

## Four-language competition contract

Python, C, Rust, and Swift are peers. A language is eligible to win a task only when it has a valid implementation and passing evidence for the same challenge version, input corpus, correctness oracle, and comparable execution environment.

The selection order is:

1. Reject any candidate that fails correctness, safety, schema, or resource-limit gates.
2. Compare only matching hardware/OS/toolchain profiles and identical workload inputs.
3. Compare task-relevant measurements: latency/throughput, peak memory, binary or package footprint, energy where measured, startup cost, portability, and integration cost.
4. Treat missing measurements as unknown, never as zero or a win.
5. Choose the best eligible candidate for the task and deployment target; retain a fallback and explain the trade-off.
6. If evidence is missing or incomparable, Buddy must say that no evidence-backed winner is available and use the governed default/fallback rather than inventing a ranking.

A language recommendation is task-specific. It must not become a universal ranking of languages.

## Current challenge reconciliation

The reviewed canonical catalog at the snapshot above identifies RE-BIN-001 and VC-INDEX-001 as implemented. It lists VC-LOG-001 as `spec_only` and the remaining catalog entries as specification-only. This Swift repository's README records Swift fixtures for RE-BIN-001, VC-INDEX-001, and VC-LOG-001.

That difference is an integration item, not permission to change canonical status unilaterally. Preserve the Swift VC-LOG-001 work. Reconcile it by verifying the exact Swift fixture and producing equivalent Python, C, and Rust implementations against the canonical inputs and oracle. Only the canonical Dreamcobots challenge catalog may promote the challenge after all required evidence passes.

## Seven-college strategy alignment

The seven progressive Training Strategy Colleges are being defined in Dreamcobots PR #19491, which is currently an open draft documentation PR at the reviewed snapshot. Treat that proposal as pending until merged and validated. Once canonicalized, Swift participates wherever the task is suitable for native Apple execution, device-local inference, systems integration, or measured performance. Do not create a second Swift-only curriculum or fork the shared method catalog. Swift-specific lesson content may explain implementation details while retaining the shared college, task-family, and evidence identifiers.

## Sync checklist

- [ ] Read the current Dreamcobots main commit and current shared contract versions.
- [ ] Compare Swift package and fixtures with canonical challenge input/output schemas.
- [ ] Preserve every unique Swift source file and existing platform capability.
- [ ] Resolve semantic overlap through shared tests, not blind file copying.
- [ ] Run `swift package resolve`, `swift build --configuration release`, and `swift test` on macOS.
- [ ] Run the same challenge fixtures and record exact source commits, toolchains, hardware, inputs, outputs, and resource measurements.
- [ ] Verify the Python, C, Rust, and Swift submissions are all pinned and clean before comparison.
- [ ] Update canonical challenge status only through the Dreamcobots review process.
- [ ] Open a PR with a preservation report, duplicate-resolution report, and exact-head CI evidence.

## Readiness truth

A Swift CI pass proves only the checks that actually ran on that exact commit. It does not by itself prove a physical Mac runtime session, production deployment, CoreML model training, universal task superiority, or Buddy's live integration. Keep each claim tied to its own reproducible evidence.
