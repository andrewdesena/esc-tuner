#!/usr/bin/env bash
# ESC Tuner Task #2 Demo: Domain Model & Local Storage
# This script demonstrates the profile lifecycle: create → save → reload → modify → save

set -e

echo "=== ESC Tuner Task #2 Demo: Domain Model & Local Storage ==="
echo ""

# Run the Swift demo
swift "$(dirname "$0")/demo_task2.swift"

echo ""
echo "Demo completed successfully!"