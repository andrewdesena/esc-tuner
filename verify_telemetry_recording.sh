#!/bin/bash
set -e

echo "=== ESC Tuner Task #14: Telemetry Session Recording Verification ==="
echo ""

cd "$(dirname "$0")/ios"

echo "Building TelemetryCore target..."
swift build --target TelemetryCore 2>&1 | tee /tmp/build_output.txt

if [ ${PIPESTATUS[0]} -ne 0 ]; then
    echo "❌ Build failed"
    exit 1
fi

echo "✓ Build successful"
echo ""

echo "Running TelemetrySessionRecordingTests..."
swift test --filter TelemetrySessionRecordingTests 2>&1 | tee /tmp/test_output.txt

TEST_EXIT=${PIPESTATUS[0]}

if [ $TEST_EXIT -eq 0 ]; then
    echo ""
    echo "✅ All telemetry session recording tests passed!"
    echo ""
    echo "Test coverage:"
    echo "  - Start/stop recording"
    echo "  - Recording duration accuracy"
    echo "  - Recording with no samples"
    echo "  - Multiple recording sessions"
    echo "  - Session summary statistics"
    echo "  - Save session to profile"
    echo "  - Save to nonexistent profile (error handling)"
    echo "  - Replay session"
    echo "  - Replay pause/resume"
    echo "  - Replay sample reconstruction"
    echo "  - Stop cancels recording and replay"
    echo "  - Formatted duration"
    echo "  - Recording during demo mode"
    exit 0
else
    echo ""
    echo "❌ Tests failed"
    exit 1
fi