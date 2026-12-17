SWIFT ?= swift
SWIFTC ?= swiftc
.PHONY: build test lint re clean

build:
	$(SWIFT) build --configuration release

test: build
	$(SWIFT) test --parallel

lint:
	@command -v swift-format >/dev/null || { echo "swift-format is required (install with: brew install swift-format)." >&2; exit 1; }
	@changed_files="$$(git diff --name-only origin/main...HEAD -- '*.swift')"; \
	if [ -n "$$changed_files" ]; then swift-format lint --strict $$changed_files; else echo "No changed Swift files; preserving the existing formatting baseline."; fi

re: build
	@mkdir -p .build/re
	@find Sources -type f -name '*.swift' -print | sort > .build/re/source-files.txt
	@test -s .build/re/source-files.txt || { echo "No Swift source files found under Sources/." >&2; exit 1; }
	$(SWIFTC) -emit-sil -module-name DreamCoSwiftPlatform $$(cat .build/re/source-files.txt) > .build/re/module.sil
	$(SWIFTC) -dump-ast -module-name DreamCoSwiftPlatform $$(cat .build/re/source-files.txt) > .build/re/module.ast.txt
	@build_bin="$( $(SWIFT) build --configuration release --show-bin-path )"; \
	objects="$(find "$build_bin" -type f -name '*.o' -print)"; \
	[ -n "$objects" ] || { echo "No release object files found under $build_bin." >&2; exit 1; }; \
	demangler="$(xcrun --find swift-demangle 2>/dev/null || command -v swift-demangle || true)"; \
	if [ -z "$demangler" ]; then echo "swift-demangle is required from the selected Xcode toolchain." >&2; exit 1; fi; \
	while IFS= read -r object; do nm -g "$object"; done <<EOF | "$demangler" > .build/re/symbols.demangled.txt
$objects
EOF
	@test -s .build/re/module.sil -a -s .build/re/module.ast.txt -a -s .build/re/symbols.demangled.txt || { echo "Swift SIL, AST, or symbol inspection artifact is missing or empty." >&2; exit 1; }
	@echo "SIL, AST, and demangled symbols written to .build/re/"

clean:
	$(SWIFT) package clean
