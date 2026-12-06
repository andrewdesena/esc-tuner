#!/usr/bin/env bash
# Executes behavioral tests and real loopback WebSocket integration.
set -euo pipefail
cd "$(dirname "$0")"
python3 scripts/verify_telemetry.py
xcrun --sdk iphonesimulator swiftc -typecheck \
  -target arm64-apple-ios17.0-simulator \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  ios/ESCTuner/Sources/Network/TelemetryClient.swift \
  ios/ESCTuner/Sources/Views/TelemetryDashboardView.swift
