#!/bin/bash
# Task #4 Verification Script
# Visual Parameter Explanations

echo "=== Task #4 Verification: Visual Parameter Explanations ==="
echo ""

# Check iOS files
echo "📱 iOS Files:"
ios_files=(
    "ios/ESCTuner/Sources/Views/ParameterListView.swift"
    "ios/ESCTuner/Sources/Network/WiFiLinkerClient.swift"
    "ios/ESCTuner/Tests/ParameterMetadataTests.swift"
)

for file in "${ios_files[@]}"; do
    if [ -f "$file" ]; then
        lines=$(wc -l < "$file")
        echo "  ✅ $file ($lines lines)"
    else
        echo "  ❌ $file (MISSING)"
    fi
done

echo ""

# Check Android files
echo "🤖 Android Files:"
android_files=(
    "android/app/src/main/java/com/esctuner/ui/ParameterListScreen.kt"
    "android/app/src/main/java/com/esctuner/network/WiFiLinkerClient.kt"
    "android/app/test/java/com/esctuner/test/ParameterMetadataTest.kt"
)

for file in "${android_files[@]}"; do
    if [ -f "$file" ]; then
        lines=$(wc -l < "$file")
        echo "  ✅ $file ($lines lines)"
    else
        echo "  ❌ $file (MISSING)"
    fi
done

echo ""

# Check documentation
echo "📚 Documentation:"
docs=(
    "TASK_4_SUMMARY.md"
    "TASK_4_OUTPUT.json"
)

for file in "${docs[@]}"; do
    if [ -f "$file" ]; then
        lines=$(wc -l < "$file")
        echo "  ✅ $file ($lines lines)"
    else
        echo "  ❌ $file (MISSING)"
    fi
done

echo ""

# Count total lines
echo "📊 Total Lines of Code:"
total=0
for file in "${ios_files[@]}" "${android_files[@]}"; do
    if [ -f "$file" ]; then
        lines=$(wc -l < "$file")
        total=$((total + lines))
    fi
done
echo "  Source code: $total lines"

doc_total=0
for file in "${docs[@]}"; do
    if [ -f "$file" ]; then
        lines=$(wc -l < "$file")
        doc_total=$((doc_total + lines))
    fi
done
echo "  Documentation: $doc_total lines"
echo "  Grand total: $((total + doc_total)) lines"

echo ""

# Check for key features
echo "✨ Key Features:"
echo "  Checking ParameterMetadata helper..."
if grep -q "ParameterMetadata" ios/ESCTuner/Sources/Network/WiFiLinkerClient.swift; then
    echo "  ✅ iOS ParameterMetadata found"
else
    echo "  ❌ iOS ParameterMetadata missing"
fi

if grep -q "object ParameterMetadata" android/app/src/main/java/com/esctuner/network/WiFiLinkerClient.kt; then
    echo "  ✅ Android ParameterMetadata found"
else
    echo "  ❌ Android ParameterMetadata missing"
fi

echo "  Checking parameter descriptions..."
if grep -q "Arms or disarms the ESC" ios/ESCTuner/Sources/Network/WiFiLinkerClient.swift; then
    echo "  ✅ iOS descriptions found"
else
    echo "  ❌ iOS descriptions missing"
fi

if grep -q "Arms or disarms the ESC" android/app/src/main/java/com/esctuner/network/WiFiLinkerClient.kt; then
    echo "  ✅ Android descriptions found"
else
    echo "  ❌ Android descriptions missing"
fi

echo "  Checking UI components..."
if grep -q "ParameterListView" ios/ESCTuner/Sources/Views/ParameterListView.swift; then
    echo "  ✅ iOS ParameterListView found"
else
    echo "  ❌ iOS ParameterListView missing"
fi

if grep -q "ParameterListScreen" android/app/src/main/java/com/esctuner/ui/ParameterListScreen.kt; then
    echo "  ✅ Android ParameterListScreen found"
else
    echo "  ❌ Android ParameterListScreen missing"
fi

echo ""
echo "=== Verification Complete ==="