# Agent Engineering Contract — Swift Platform

## Required workflow
- Read `README.md`, `CONTRIBUTING.md`, `OPERATIONS.md`, `Package.swift`, and relevant tests/contracts before changing behavior.
- Preserve the Swift package's supported platform declarations, public API, concurrency behavior, and security contracts.
- Keep the Arena submission and its contract tests intact.
- Never commit, promote, or claim readiness until build, lint, tests, and required inspection checks pass on the exact proposed commit.

## Standard commands
- Build: `make build`
- Tests: `make test`
- Lint/static analysis: `make lint`
- Reverse engineering: `make re`
- Clean generated output: `make clean`

## Reverse-engineering and safety
- `make re` emits Swift SIL, compiler AST, and demangled symbols under `.build/re/`.
- Use LLDB only against locally built/test fixtures or explicitly authorized processes.
- Inspect repository-built artifacts or binaries explicitly authorized for analysis. Never execute unknown binaries.
- Missing tools, failed commands, and missing artifacts are failures; do not use `|| true`, suppress diagnostics, or create empty success artifacts.

## Swift conventions
- Keep Swift formatting strict and package builds reproducible.
- Preserve actor isolation, Sendable constraints, and explicit error handling.
- Do not weaken tests or compiler diagnostics to obtain a green build.
