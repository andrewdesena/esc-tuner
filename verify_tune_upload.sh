#!/bin/bash

# ESC Tuner - Community Tune Library Upload Verification (Task #12)
# This script verifies that all Task #12 files are present and correctly structured

set -e

echo "🎵 ESC Tuner - Community Tune Library Upload Verification (Task #12)"
echo "================================================================"
echo ""

PASSED=0
FAILED=0

# Function to check if a file exists
check_file() {
    local file=$1
    local description=$2
    
    if [ -f "$file" ]; then
        echo "✅ $description"
        ((PASSED++))
    else
        echo "❌ $description - MISSING: $file"
        ((FAILED++))
    fi
}

# Function to check if a file contains a pattern
check_pattern() {
    local file=$1
    local pattern=$2
    local description=$3
    
    if [ -f "$file" ] && grep -q "$pattern" "$file" 2>/dev/null; then
        echo "✅ $description"
        ((PASSED++))
    else
        echo "❌ $description - Pattern not found in $file"
        ((FAILED++))
    fi
}

echo "📁 Checking iOS Implementation Files..."
echo ""

# Check model files
check_file "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "Tune Upload Models"
check_pattern "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "TuneUploadRequest" "TuneUploadRequest model"
check_pattern "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "TuneUploadResult" "TuneUploadResult model"
check_pattern "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "TuneUploadError" "TuneUploadError enum"
check_pattern "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "UserUploadedTunesInfo" "UserUploadedTunesInfo model"

echo ""

# Check service files
check_file "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "Tune Upload Service"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "TuneUploadServiceProtocol" "TuneUploadServiceProtocol"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "MockTuneUploadService" "MockTuneUploadService"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "uploadTune" "uploadTune method"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "getUserTunes" "getUserTunes method"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "updateTune" "updateTune method"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "deleteTune" "deleteTune method"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "validateProfileForUpload" "validateProfileForUpload method"

echo ""

# Check view model files
check_file "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "Tune Upload View Model"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "TuneUploadViewModel" "TuneUploadViewModel class"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "MyUploadedTunesViewModel" "MyUploadedTunesViewModel class"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "uploadTune" "uploadTune method"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "validateInputs" "validateInputs method"

echo ""

# Check view files
check_file "ios/ESCTuner/Sources/Views/TuneUploadViews.swift" "Tune Upload Views"
check_pattern "ios/ESCTuner/Sources/Views/TuneUploadViews.swift" "UploadTuneView" "UploadTuneView"
check_pattern "ios/ESCTuner/Sources/Views/TuneUploadViews.swift" "MyUploadedTunesView" "MyUploadedTunesView"
check_pattern "ios/ESCTuner/Sources/Views/TuneUploadViews.swift" "UploadedTuneRowView" "UploadedTuneRowView"
check_pattern "ios/ESCTuner/Sources/Views/TuneUploadViews.swift" "UploadedTuneDetailView" "UploadedTuneDetailView"

echo ""

# Check test files
check_file "ios/ESCTuner/Tests/TuneUploadTests.swift" "Tune Upload Tests"
check_pattern "ios/ESCTuner/Tests/TuneUploadTests.swift" "TuneUploadServiceTests" "TuneUploadServiceTests"
check_pattern "ios/ESCTuner/Tests/TuneUploadTests.swift" "TuneUploadViewModelTests" "TuneUploadViewModelTests"
check_pattern "ios/ESCTuner/Tests/TuneUploadTests.swift" "MyUploadedTunesViewModelTests" "MyUploadedTunesViewModelTests"
check_pattern "ios/ESCTuner/Tests/TuneUploadTests.swift" "TuneUploadModelsTests" "TuneUploadModelsTests"

echo ""

# Check documentation
check_file "docs/TASK_12_IMPLEMENTATION_SUMMARY.md" "Task #12 Implementation Summary"
check_file "docs/TASK_12_DEMO_GUIDE.md" "Task #12 Demo Guide"

echo ""

# Check integration with existing code
echo "🔗 Checking Integration with Existing Code..."
echo ""

check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "CommunityTune" "Uses CommunityTune model from Task #11"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "AuthenticationServiceProtocol" "Uses authentication from Task #9"
check_pattern "ios/ESCTuner/Sources/Models/TuneUploadModels.swift" "Profile" "Uses Profile model from Task #2"

echo ""

# Check key features
echo "✨ Checking Key Features..."
echo ""

check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "sharedBy" "Attribution support (sharedBy)"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "sharedByName" "Attribution support (sharedByName)"
check_pattern "ios/ESCTuner/Sources/Services/TuneUploadService.swift" "validateProfileForUpload" "Validation support"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "showUploadSuccess" "Success feedback"
check_pattern "ios/ESCTuner/Sources/ViewModels/TuneUploadViewModel.swift" "errorMessage" "Error feedback"

echo ""

# Summary
echo "================================================================"
echo "📊 Verification Summary:"
echo "   ✅ Passed: $PASSED"
echo "   ❌ Failed: $FAILED"
echo ""

if [ $FAILED -eq 0 ]; then
    echo "✅ Task #12 Verification Complete!"
    echo ""
    echo "Next steps:"
    echo "1. Review TASK_12_IMPLEMENTATION_SUMMARY.md for architecture details"
    echo "2. Review TASK_12_DEMO_GUIDE.md for demo instructions"
    echo "3. Integrate with main app navigation"
    echo "4. Test with real backend (when available)"
    exit 0
else
    echo "❌ Verification failed - $FAILED checks did not pass"
    exit 1
fi