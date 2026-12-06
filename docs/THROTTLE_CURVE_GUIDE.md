# Throttle Curve Editor - Quick Reference

## Overview

The Throttle Curve Editor allows users to create custom throttle response curves by manipulating control points on a graph. The curve maps throttle input (0-100%) to throttle output (0-100%) using linear interpolation.

## Concepts

### Control Points
- Each point represents an (input%, output%) coordinate
- Points are automatically sorted by input percentage
- Minimum 2 points required, maximum unlimited
- Points can be dragged to modify the curve

### Linear Interpolation
The curve uses linear interpolation between control points:
```
For input between point1 and point2:
output = point1.output + ((input - point1.input) / (point2.input - point1.input)) * (point2.output - point1.output)
```

### Boundary Conditions
- Input < 0% → clamped to 0%
- Input > 100% → clamped to 100%
- Input before first point → returns first point's output
- Input after last point → returns last point's output

## Presets

### Linear (Default)
```
Points: (0,0), (100,100)
Use case: Standard 1:1 throttle response
```

### Aggressive
```
Points: (0,0), (30,60), (70,90), (100,100)
Use case: Racing - quick throttle response at low inputs
```

### Progressive
```
Points: (0,0), (50,25), (80,60), (100,100)
Use case: Crawling - smooth, gradual power delivery
```

### Digital
```
Points: (0,0), (50,100), (100,100)
Use case: Instant full power at 50% input
```

## JSON Format

### Export Format
```json
{
  "name": "My Custom Curve",
  "points": [
    {"input": 0, "output": 0},
    {"input": 50, "output": 75},
    {"input": 100, "output": 100}
  ]
}
```

### Import
```swift
// iOS
let curve = ThrottleCurve.fromJSON(jsonDict)

// Android
val curve = ThrottleCurve.fromJSON(jsonObject)
```

## API Reference

### ThrottleCurve

#### Properties
- `points: [ThrottleCurvePoint]` - Array of control points (sorted by input)
- `name: String` - Curve name/label

#### Methods

**`outputFor(input: Double) -> Double`**
Calculate output percentage for given input percentage.
```swift
let curve = ThrottleCurve()
let output = curve.outputFor(input: 50) // Returns 50.0 for linear curve
```

**`samplePoints(count: Int = 50) -> [(input: Double, output: Double)]`**
Generate sample points for rendering the curve.
```swift
let samples = curve.samplePoints(count: 100)
// Returns 100 points evenly distributed from 0-100% input
```

**`addPoint(inputPercent: Double, outputPercent: Double)`**
Add a new control point (automatically sorts).
```swift
curve.addPoint(inputPercent: 50, outputPercent: 75)
```

**`removePoint(id: UUID)`**
Remove a point by ID (maintains minimum 2 points).
```swift
curve.removePoint(id: pointId)
```

**`movePoint(id: UUID, inputPercent: Double, outputPercent: Double)`**
Move an existing point to new position.
```swift
curve.movePoint(id: pointId, inputPercent: 60, outputPercent: 80)
```

**`toJSON() -> [String: Any]`**
Export curve to JSON dictionary.
```swift
let json = curve.toJSON()
```

**`fromJSON(_ json: [String: Any]) -> ThrottleCurve?`**
Import curve from JSON dictionary.
```swift
if let curve = ThrottleCurve.fromJSON(jsonDict) {
    // Successfully imported
}
```

### ThrottleCurvePoint

#### Properties
- `id: UUID` - Unique identifier
- `inputPercent: Double` - Input percentage (0-100, clamped)
- `outputPercent: Double` - Output percentage (0-100, clamped)

#### Initialization
```swift
let point = ThrottleCurvePoint(inputPercent: 50, outputPercent: 75)
```

## View Model Usage

### iOS (SwiftUI)

```swift
@StateObject private var viewModel = ThrottleCurveViewModel()

// Access curve
let curve = viewModel.curve

// Add point
viewModel.addPoint(inputPercent: 50, outputPercent: 75)

// Remove point
viewModel.removePoint(id: pointId)

// Apply preset
viewModel.applyPreset(ThrottleCurve.aggressiveCurve())

// Export to JSON
let json = viewModel.exportToJSON()

// Save to profile (requires client)
try await viewModel.saveToProfile()

// Load from profile
try await viewModel.loadFromProfile()
```

### Android (Jetpack Compose)

```kotlin
val viewModel: ThrottleCurveViewModel = remember { ThrottleCurveViewModel() }
val curve by viewModel.curve.collectAsState()

// Add point
viewModel.addPoint(50.0, 75.0)

// Remove point
viewModel.deletePoint(pointId)

// Apply preset
viewModel.applyPreset(ThrottleCurve.aggressiveCurve())

// Export to JSON
viewModel.exportToJSON()

// Save to profile (requires client)
viewModel.saveToProfile()
```

## UI Components

### iOS Components

- **`ThrottleCurveEditorView`** - Main editor screen
- **`CurvePreviewView`** - Canvas-based curve rendering
- **`DraggablePointView`** - Interactive point overlay
- **`PointRowView`** - Point list item
- **`JSONExportSheet`** - Export dialog

### Android Components

- **`ThrottleCurveEditorScreen`** - Main editor screen
- **`CurvePreviewCanvas`** - Custom canvas rendering
- **`PointCard`** - Point list item
- Export dialog with clipboard support

## Integration Example

### iOS ContentView Integration

```swift
struct ContentView: View {
    @State private var showCurveEditor = false
    
    var body: some View {
        NavigationView {
            VStack {
                Button("Edit Throttle Curve") {
                    showCurveEditor = true
                }
                
                .sheet(isPresented: $showCurveEditor) {
                    NavigationView {
                        ThrottleCurveEditorView()
                    }
                }
            }
        }
    }
}
```

### Android Navigation Integration

```kotlin
// In MainActivity or navigation graph
Button(onClick = {
    navController.navigate("throttle_curve_editor")
}) {
    Text("Edit Throttle Curve")
}

// In navigation setup
composable("throttle_curve_editor") {
    ThrottleCurveEditorScreen(
        onNavigateBack = { navController.popBackStack() }
    )
}
```

## Testing

### Run iOS Tests
```bash
cd /Users/andrewdesena/esc-tuner/ios
xcodebuild test -project ESCTuner.xcodeproj -scheme ESCTuner -destination 'platform=iOS Simulator,name=iPhone 15'
```

### Run Android Tests
```bash
cd /Users/andrewdesena/esc-tuner/android
./gradlew test
```

### Test Coverage
- Curve math and interpolation
- Boundary conditions
- Point operations (add/remove/move)
- JSON serialization/deserialization
- Preset validation
- View model state management
- Drag state handling

## Common Patterns

### Creating a Custom Curve
```swift
var curve = ThrottleCurve(name: "My Tune")
curve.addPoint(inputPercent: 0, outputPercent: 0)
curve.addPoint(inputPercent: 40, outputPercent: 70)
curve.addPoint(inputPercent: 100, outputPercent: 100)
```

### Sampling for Rendering
```swift
let samples = curve.samplePoints(count: 100)
for (input, output) in samples {
    // Draw point at (input%, output%)
}
```

### Exporting to Share
```swift
let json = curve.toJSON()
if let data = try? JSONSerialization.data(withJSONObject: json),
   let jsonString = String(data: data, encoding: .utf8) {
    // Share or save jsonString
}
```

### Loading from Shared Tune
```swift
if let data = jsonString.data(using: .utf8),
   let jsonDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
   let curve = ThrottleCurve.fromJSON(jsonDict) {
    // Use the loaded curve
}
```

## Performance Tips

1. **Sampling Count**: Use 50-100 points for smooth rendering
   - Too few: jagged curve
   - Too many: unnecessary CPU usage

2. **Point Limits**: Keep points under 20 for best performance
   - More points = more interpolation calculations
   - UI can become cluttered

3. **Real-time Updates**: Drag updates are efficient
   - Only recalculates affected segment
   - Canvas redraws are optimized

## Troubleshooting

### Curve Not Updating
- Check that view model is observable (@Published / StateFlow)
- Ensure UI is observing the correct state

### Points Not Draggable
- Verify gesture recognizers are attached
- Check that point IDs are unique

### JSON Export Failing
- Ensure curve has at least 2 points
- Verify JSON serialization is enabled

### Save to Profile Failing
- Check that client is connected
- Verify parameter name is correct
- Handle network errors gracefully

## Best Practices

1. **Always validate input** - clamp to 0-100% range
2. **Sort points by input** - maintains curve integrity
3. **Maintain minimum points** - don't allow < 2 points
4. **Use presets as starting points** - users can customize from there
5. **Provide visual feedback** - show curve updates in real-time
6. **Handle edge cases** - empty curves, single points, vertical segments
7. **Test boundary conditions** - inputs at 0%, 100%, outside range
8. **Export/import consistently** - use same JSON format everywhere

## Future Enhancements

- **Spline interpolation** - smoother curves
- **Curve smoothing** - automatic point adjustment
- **Curve comparison** - overlay multiple curves
- **Curve blending** - interpolate between curves
- **Animation** - animate curve changes
- **Undo/redo** - history management
- **Curve validation** - warn about extreme curves
- **Curve templates** - save custom presets

## Resources

- **Full Documentation:** `/Users/andrewdesena/esc-tuner/TASK_5_SUMMARY.md`
- **iOS Source:** `/Users/andrewdesena/esc-tuner/ios/ESCTuner/Sources/`
- **Android Source:** `/Users/andrewdesena/esc-tuner/android/app/src/main/java/com/esctuner/`
- **Tests:** See respective test files in each platform

## Support

For issues or questions:
1. Check the test files for usage examples
2. Review the TASK_5_SUMMARY.md for architecture details
3. Run the verification script: `./verify_task5.sh`