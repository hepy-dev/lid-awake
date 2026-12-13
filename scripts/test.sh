#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT

swiftc -target "$(uname -m)-apple-macosx14.0" \
  Sources/L10n.swift Sources/SleepController.swift Tests/SleepControllerTests.swift \
  -o "$TEST_DIR/SleepControllerTests"
"$TEST_DIR/SleepControllerTests"
