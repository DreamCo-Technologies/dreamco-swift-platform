SWIFT ?= swift
SWIFTC ?= swiftc
SWIFT_DEMANGLE ?= $(shell xcrun --find swift-demangle 2>/dev/null || command -v swift-demangle)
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
	@test -n "$(SWIFT_DEMANGLE)" || { echo "swift-demangle is required in the active Apple toolchain." >&2; exit 1; }
	@mkdir -p .build/re
	@find Sources -type f -name '*.swift' -print | sort > .build/re/source-files.txt
	@test -s .build/re/source-files.txt || { echo "No Swift source files found under Sources/." >&2; exit 1; }
	$(SWIFTC) -emit-sil -whole-module-optimization -module-name DreamCoSwiftPlatform -o .build/re/module.sil $$(cat .build/re/source-files.txt)
	$(SWIFTC) -dump-ast -module-name DreamCoSwiftPlatform $$(cat .build/re/source-files.txt) > .build/re/module.ast.txt 2>&1
	@grep -q '^(source_file ' .build/re/module.ast.txt || { echo "Swift AST dump contains no source-file nodes." >&2; exit 1; }
	@find .build -type f -path '*/release/*' -name '*.o' -print > .build/re/object-files.txt
	@test -s .build/re/object-files.txt || { echo "No release object files found under .build/." >&2; exit 1; }
	@while IFS= read -r object; do nm -g "$$object" || exit $$?; done < .build/re/object-files.txt > .build/re/symbols.raw.txt
	@test -s .build/re/symbols.raw.txt || { echo "Release object files produced no inspectable symbols." >&2; exit 1; }
	$(SWIFT_DEMANGLE) < .build/re/symbols.raw.txt > .build/re/symbols.demangled.txt
	@test -s .build/re/module.sil -a -s .build/re/module.ast.txt -a -s .build/re/symbols.demangled.txt || { echo "Swift SIL, AST, or symbol inspection artifact is missing or empty." >&2; exit 1; }
	@echo "SIL, AST, and demangled symbols written to .build/re/"

clean:
	$(SWIFT) package clean
