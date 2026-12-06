#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
binary="${TMPDIR:?}/esc-tuner-task2-demo-$$"
trap 'rm -f "$binary"' EXIT
swiftc ios/ESCTuner/Sources/Models/DomainModels.swift ios/ESCTuner/Sources/Models/LocalStorage.swift demo_task2.swift -o "$binary"
"$binary"
