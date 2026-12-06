#!/bin/bash

# Task #5 Verification Script
# Checks that all throttle curve editor files were created

set -e

echo "🔍 Verifying Task #5: Throttle Curve Editor Implementation"
echo "=========================================================="
echo ""

# Color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Counter
FILES_FOUND=0
FILES_MISSING=0

check_file() {
    local file=$1
    local description=$2
    
    if [ -f "$file" ]; then
        echo -e "${GREEN}✅${NC} $description"
        echo "   Path: $file"
        echo "   Size: $(wc -l < "$file") lines"
        ((FILES_FOUND++))
    else
        echo -e "${RED}❌${NC} $description"
        echo "   Expected: $file"
        ((FILES_MISSING++))
    fi
    echo ""
}

echo "📱 iOS Implementation:"
echo "---------------------"
check_file "/Users/andrewdesena/esc-tuner/ios/ESCTuner/Sources/Models/ThrottleCurve.swift" "Throttle Curve Domain Model"
check_file "/Users/andrewdesena/esc-tuner/ios/ESCTuner/Sources/Views/ThrottleCurveEditorView.swift" "Throttle Curve Editor UI"
check_file "/Users/andrewdesena/esc-tuner/ios/ESCTuner/Tests/ThrottleCurveTests.swift" "Throttle Curve Tests"

echo "🤖 Android Implementation:"
echo "-------------------------"
check_file "/Users/andrewdesena/esc-tuner/android/app/src/main/java/com/esctuner/models/ThrottleCurve.kt" "Throttle Curve Domain Model"
check_file "/Users/andrewdesena/esc-tuner/android/app/src/main/java/com/esctuner/ui/ThrottleCurveEditorScreen.kt" "Throttle Curve Editor UI"
check_file "/Users/andrewdesena/esc-tuner/android/app/test/java/com/esctuner/models/ThrottleCurveTest.kt" "Throttle Curve Tests"

echo "📚 Documentation:"
echo "-----------------"
check_file "/Users/andrewdesena/esc-tuner/TASK_5_SUMMARY.md" "Task Summary"

echo "=========================================================="
echo ""
echo "📊 Summary:"
echo "   Files found: $FILES_FOUND"
echo "   Files missing: $FILES_MISSING"
echo ""

if [ $FILES_MISSING -eq 0 ]; then
    echo -e "${GREEN}✅ All files verified successfully!${NC}"
    echo ""
    echo "🎉 Task #5 Implementation Complete!"
    echo ""
    echo "Next steps:"
    echo "1. Integrate ThrottleCurveEditorView into iOS ContentView"
    echo "2. Integrate ThrottleCurveEditorScreen into Android navigation"
    echo "3. Run tests to verify functionality"
    echo "4. Demo the drag-and-drop curve editor"
    exit 0
else
    echo -e "${RED}❌ Some files are missing. Please check the output above.${NC}"
    exit 1
fi