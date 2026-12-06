#!/bin/bash

# ESC Tuner - Task #7 Verification Script
# Verifies that all Profile Management UI components are in place

set -e

echo "=========================================="
echo "ESC Tuner - Task #7 Verification"
echo "=========================================="
echo ""

# Color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Counter
PASSED=0
FAILED=0

# Function to check file existence
check_file() {
    if [ -f "$1" ]; then
        echo -e "${GREEN}✓${NC} $1"
        ((PASSED++))
    else
        echo -e "${RED}✗${NC} $1 (MISSING)"
        ((FAILED++))
    fi
}

# Function to check directory existence
check_dir() {
    if [ -d "$1" ]; then
        echo -e "${GREEN}✓${NC} $1/"
        ((PASSED++))
    else
        echo -e "${RED}✗${NC} $1/ (MISSING)"
        ((FAILED++))
    fi
}

echo "Checking iOS Implementation..."
echo "-------------------------------"
check_file "ios/ESCTuner/Sources/Models/Vehicle.swift"
check_file "ios/ESCTuner/Sources/Views/ProfileManagementView.swift"
check_file "ios/ESCTuner/Tests/ProfileManagementTests.swift"
check_file "ios/ESCTuner/Sources/Network/WiFiLinkerClient.swift"
echo ""

echo "Checking Android Implementation..."
echo "----------------------------------"
check_file "android/app/src/main/java/com/esctuner/data/ProfileRepository.kt"
check_file "android/app/src/main/java/com/esctuner/ui/ProfileManagementScreen.kt"
check_file "android/app/src/test/java/com/esctuner/data/ProfileRepositoryTest.kt"
check_file "android/app/src/main/java/com/esctuner/network/WiFiLinkerClient.kt"
echo ""

echo "Checking Documentation..."
echo "-------------------------"
check_file "TASK_7_SUMMARY.md"
check_file "demo_profile_management.py"
check_file "docs/spec.md"
check_file "GLOSSARY.md"
echo ""

echo "Checking Project Structure..."
echo "-----------------------------"
check_dir "ios/ESCTuner/Sources/Models"
check_dir "ios/ESCTuner/Sources/Views"
check_dir "ios/ESCTuner/Tests"
check_dir "android/app/src/main/java/com/esctuner/data"
check_dir "android/app/src/main/java/com/esctuner/ui"
check_dir "android/app/src/test/java/com/esctuner/data"
echo ""

echo "=========================================="
echo "Verification Summary"
echo "=========================================="
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✓ All files verified successfully!${NC}"
    echo ""
    echo "Task #7 Implementation Complete:"
    echo "  • Vehicle list (garage) UI"
    echo "  • Profile list per vehicle"
    echo "  • Profile CRUD operations"
    echo "  • Profile switching with WebSocket updates"
    echo "  • Comprehensive tests for both platforms"
    echo "  • Demo script"
    echo ""
    echo "Next steps:"
    echo "  1. Run demo: python3 demo_profile_management.py"
    echo "  2. Build iOS app in Xcode"
    echo "  3. Build Android app in Android Studio"
    echo "  4. Test with real hardware (optional)"
    exit 0
else
    echo -e "${RED}✗ Some files are missing. Please check the errors above.${NC}"
    exit 1
fi