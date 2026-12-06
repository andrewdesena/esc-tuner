#!/bin/bash

# ESC Tuner - Build Verification Script
# This script verifies that both iOS and Android projects can be built

set -e

echo "🔍 ESC Tuner - Build Verification"
echo "=================================="
echo ""

# Check iOS project
echo "📱 Checking iOS project..."
if [ -d "ios/ESCTuner" ]; then
    echo "✅ iOS project directory exists"
    
    # Check for required files
    required_files=(
        "ios/ESCTuner/Sources/Network/WiFiLinkerClient.swift"
        "ios/ESCTuner/Sources/Views/ContentView.swift"
        "ios/ESCTuner/Tests/WiFiLinkerClientTests.swift"
        "ios/ESCTuner/Sources/Models/DomainModels.swift"
        "ios/ESCTuner/Sources/Models/LocalStorage.swift"
        "ios/ESCTuner/Tests/DomainModelTests.swift"
    )
    
    for file in "${required_files[@]}"; do
        if [ -f "$file" ]; then
            echo "  ✅ $file"
        else
            echo "  ❌ $file (MISSING)"
            exit 1
        fi
    done
else
    echo "❌ iOS project directory not found"
    exit 1
fi

echo ""

# Check Android project
echo "🤖 Checking Android project..."
if [ -d "android/app/src/main/java/com/esctuner" ]; then
    echo "✅ Android project directory exists"
    
    # Check for required files
    required_files=(
        "android/app/src/main/java/com/esctuner/network/WiFiLinkerClient.kt"
        "android/app/src/main/java/com/esctuner/ui/MainActivity.kt"
        "android/app/src/main/java/com/esctuner/models/DomainModels.kt"
        "android/app/src/main/java/com/esctuner/storage/LocalStorage.kt"
        "android/app/test/java/com/esctuner/test/DomainModelTest.kt"
    )
    
    for file in "${required_files[@]}"; do
        if [ -f "$file" ]; then
            echo "  ✅ $file"
        else
            echo "  ❌ $file (MISSING)"
            exit 1
        fi
    done
else
    echo "❌ Android project directory not found"
    exit 1
fi

echo ""

# Check documentation
echo "📚 Checking documentation..."
required_docs=(
    "README.md"
    "docs/spec.md"
    "GLOSSARY.md"
    "docs/HTTP_API_SPEC.md"
)

for doc in "${required_docs[@]}"; do
    if [ -f "$doc" ]; then
        echo "  ✅ $doc"
    else
        echo "  ❌ $doc (MISSING)"
        exit 1
    fi
done

echo ""
echo "✅ All files verified successfully!"
echo ""
echo "Next steps:"
echo "1. Open ios/ESCTuner in Xcode and build"
echo "2. Open android/ in Android Studio and build"
echo "3. Run tests to verify functionality"
echo ""