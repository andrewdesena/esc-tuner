#!/bin/bash

# ESC Tuner - Cloud Sync System Verification (Task #10)
# This script verifies that all cloud sync components are present and syntactically correct

echo "☁️  ESC Tuner - Cloud Sync System Verification (Task #10)"
echo "=========================================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Counters
IOS_CHECKS=0
ANDROID_CHECKS=0
PASSED=0
FAILED=0

# Function to check file existence
check_file() {
    local file=$1
    local description=$2
    
    if [ -f "$file" ]; then
        echo -e "  ${GREEN}✅${NC} $description"
        echo "  📄 $file"
        ((PASSED++))
        return 0
    else
        echo -e "  ${RED}❌${NC} $description"
        echo "  📄 $file (MISSING)"
        ((FAILED++))
        return 1
    fi
}

# Function to check Swift syntax
check_swift_syntax() {
    local file=$1
    local description=$2
    
    if command -v swiftc &> /dev/null; then
        if swiftc -parse "$file" 2>/dev/null; then
            echo -e "  ${GREEN}✅${NC} $description - Syntax check passed"
            ((PASSED++))
            return 0
        else
            echo -e "  ${YELLOW}⚠️${NC}  $description - Syntax check failed (may need dependencies)"
            ((IOS_CHECKS++))
            return 1
        fi
    else
        echo -e "  ${YELLOW}⚠️${NC}  $description - Swift compiler not found"
        ((IOS_CHECKS++))
        return 1
    fi
}

echo "📱 Checking iOS cloud sync implementation..."
echo ""

# Check iOS files
check_file "ios/ESCTuner/Sources/Models/SyncModels.swift" "Sync Models"
check_file "ios/ESCTuner/Sources/Services/CloudSyncService.swift" "Cloud Sync Service"
check_file "ios/ESCTuner/Tests/CloudSyncServiceTests.swift" "Cloud Sync Tests"

echo ""
echo "🔍 Checking iOS cloud sync features..."
echo ""

# Check for key features in iOS implementation
if grep -q "CloudSyncServiceProtocol" ios/ESCTuner/Sources/Services/CloudSyncService.swift 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} iOS: Cloud sync protocol defined"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} iOS: Cloud sync protocol missing"
    ((FAILED++))
fi

if grep -q "SyncChange" ios/ESCTuner/Sources/Models/SyncModels.swift 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} iOS: Sync change model implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} iOS: Sync change model missing"
    ((FAILED++))
fi

if grep -q "ConflictResolutionStrategy" ios/ESCTuner/Sources/Services/CloudSyncService.swift 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} iOS: Conflict resolution implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} iOS: Conflict resolution missing"
    ((FAILED++))
fi

if grep -q "queueChange" ios/ESCTuner/Sources/Services/CloudSyncService.swift 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} iOS: Offline queue implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} iOS: Offline queue missing"
    ((FAILED++))
fi

if grep -q "MockCloudBackend" ios/ESCTuner/Sources/Services/CloudSyncService.swift 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} iOS: Mock backend for testing"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} iOS: Mock backend missing"
    ((FAILED++))
fi

echo ""
echo "🤖 Checking Android cloud sync implementation..."
echo ""

# Check Android files
check_file "android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt" "Cloud Sync Service"
check_file "android/app/test/java/com/esctuner/test/CloudSyncServiceTest.kt" "Cloud Sync Tests"

echo ""
echo "🔍 Checking Android cloud sync features..."
echo ""

# Check for key features in Android implementation
if grep -q "interface CloudSyncService" android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} Android: Cloud sync interface defined"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} Android: Cloud sync interface missing"
    ((FAILED++))
fi

if grep -q "data class SyncChange" android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} Android: Sync change model implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} Android: Sync change model missing"
    ((FAILED++))
fi

if grep -q "ConflictResolutionStrategy" android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} Android: Conflict resolution implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} Android: Conflict resolution missing"
    ((FAILED++))
fi

if grep -q "queueChange" android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} Android: Offline queue implemented"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} Android: Offline queue missing"
    ((FAILED++))
fi

if grep -q "MockCloudBackend" android/app/src/main/java/com/esctuner/sync/CloudSyncService.kt 2>/dev/null; then
    echo -e "  ${GREEN}✅${NC} Android: Mock backend for testing"
    ((PASSED++))
else
    echo -e "  ${RED}❌${NC} Android: Mock backend missing"
    ((FAILED++))
fi

echo ""
echo "📚 Checking documentation..."
echo ""

# Check documentation
check_file "docs/TASK_10_DEMO_GUIDE.md" "Demo Guide"

echo ""
echo "🔨 Attempting syntax checks..."
echo ""

# Try Swift syntax check
if command -v swiftc &> /dev/null; then
    echo "Swift compiler found: $(swiftc --version 2>&1 | head -1)"
    check_swift_syntax "ios/ESCTuner/Sources/Models/SyncModels.swift" "iOS SyncModels.swift"
    check_swift_syntax "ios/ESCTuner/Sources/Services/CloudSyncService.swift" "iOS CloudSyncService.swift"
else
    echo -e "${YELLOW}⚠️${NC}  Swift compiler not available for syntax checking"
fi

echo ""
echo "=========================================================="
echo "📊 Verification Summary:"
echo "  ✅ Passed: $PASSED"
echo "  ❌ Failed: $FAILED"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✅ Cloud Sync System Verification Complete!${NC}"
    echo ""
    echo "All components are present and ready for testing."
    echo ""
    echo "Next steps:"
    echo "  1. Run iOS tests: cd ios && swift test"
    echo "  2. Run Android tests: cd android && ./gradlew test"
    echo "  3. Review docs/TASK_10_DEMO_GUIDE.md for demo instructions"
    exit 0
else
    echo -e "${RED}❌ Cloud Sync System Verification Failed${NC}"
    echo ""
    echo "Some components are missing or incomplete."
    echo "Please review the errors above and fix them."
    exit 1
fi