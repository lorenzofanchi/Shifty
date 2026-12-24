#!/bin/bash
# Runs the tests for the logic that doesn't need the app, without opening it.

set -euo pipefail

cd "$(dirname "$0")/.."
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

swiftc -parse-as-library Shifty/ScheduleMemory.swift Tests/ScheduleMemoryTests.swift -o "$OUT/tests"
"$OUT/tests"
