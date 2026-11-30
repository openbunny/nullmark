# Prerequisites outside mise.toml: Xcode, and LLVM and cppcheck.
# Apple's clang ships no libFuzzer or LeakSanitizer.
# NULLMARK_LLVM_BIN, when set, is the LLVM prefix these recipes prepend.
# Unset, that prefix is /opt/homebrew/opt/llvm/bin.
set shell := ["bash", "-euo", "pipefail", "-c"]

llvm_bin := env("NULLMARK_LLVM_BIN", "/opt/homebrew/opt/llvm/bin")
export PATH := llvm_bin + ":" + env("PATH")

c_sources := "CTask4PDF/*.c CTask4PDF/*/*.[ch] AppTests/Support/*.c App/*.h"

[parallel]
check: fmt-check lint typecheck test xctest fuzz coverage actions secrets reuse

ci-check: install check

install:
    mise install
    uv sync --frozen --project tests
    lefthook install

fmt:
    clang-format -i {{ c_sources }}
    swift format format --in-place --recursive App AppTests
    ruff format tests

fmt-check:
    clang-format --dry-run --Werror {{ c_sources }}
    swift format lint --strict --recursive App AppTests
    ruff format --check tests

lint: build
    swiftlint lint --strict
    ruff check tests

[working-directory('mupdf')]
mupdf:
    cmake --workflow --preset mupdf

build: mupdf
    cmake --preset dev
    cmake --build --preset dev

typecheck:
    cd tests && uv run --frozen mypy .

test: build
    ctest --preset pytest

app: mupdf
    xcodegen generate
    xcodebuild build -project Nullmark.xcodeproj -scheme Nullmark -configuration Release -derivedDataPath build/app

dist: mupdf
    #!/usr/bin/env bash
    set -euo pipefail
    xcodegen generate
    xcodebuild clean build -project Nullmark.xcodeproj -scheme Nullmark -configuration Release -derivedDataPath build/dist-derived
    app=build/dist-derived/Build/Products/Release/Nullmark.app
    version=$(xcodebuild -project Nullmark.xcodeproj -target Nullmark -configuration Release -showBuildSettings | awk '$1 == "MARKETING_VERSION" { print $3; exit }')
    test -n "$version"
    codesign --verify --strict "$app"
    entitlements=$(codesign -d --entitlements - "$app" 2>&1)
    if grep -q get-task-allow <<<"$entitlements"; then echo "$app carries get-task-allow" >&2; exit 1; fi
    archs=$(lipo -archs "$app/Contents/MacOS/Nullmark")
    if test "$archs" != arm64; then echo "$app is built for $archs, expected arm64 only" >&2; exit 1; fi
    foreign=$(otool -L "$app/Contents/MacOS/Nullmark" | tail -n +2 | awk '{ print $1 }' | grep -vE '^(/usr/lib/|/System/)' || true)
    if test -n "$foreign"; then echo "$app links outside /usr/lib and /System:" >&2; echo "$foreign" >&2; exit 1; fi
    rm -rf build/dist
    mkdir -p build/dist
    ditto -c -k --keepParent "$app" "build/dist/Nullmark-$version.zip"
    (cd build/dist && shasum -a 256 "Nullmark-$version.zip" > SHA256SUMS)

xctest: mupdf
    xcodegen generate
    xcodebuild test -project Nullmark.xcodeproj -scheme Nullmark CODE_SIGNING_ALLOWED=NO

fuzz: build
    ctest --preset fuzz

coverage: mupdf
    cmake --workflow --preset coverage
    gcovr --gcov-executable "{{llvm_bin}}/llvm-cov gcov" build/coverage

actions:
    actionlint
    zizmor --offline --pedantic .

secrets:
    gitleaks git

reuse:
    reuse lint
