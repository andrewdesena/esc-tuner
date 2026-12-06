import XCTest
@testable import ESCTuner

final class ThrottleCurveTests: XCTestCase {
    var viewModel: ThrottleCurveViewModel!
    
    override func setUp() async throws {
        viewModel = ThrottleCurveViewModel()
    }
    
    override func tearDown() async throws {
        viewModel = nil
    }
    
    // MARK: - ThrottleCurve Model Tests
    
    func testDefaultCurve() {
        let curve = ThrottleCurve()
        
        XCTAssertEqual(curve.points.count, 2)
        XCTAssertEqual(curve.name, "Linear")
        
        // Check default points
        XCTAssertEqual(curve.points[0].inputPercent, 0)
        XCTAssertEqual(curve.points[0].outputPercent, 0)
        XCTAssertEqual(curve.points[1].inputPercent, 100)
        XCTAssertEqual(curve.points[1].outputPercent, 100)
    }
    
    func testLinearInterpolation() {
        let curve = ThrottleCurve()
        
        // Test midpoint
        let midOutput = curve.outputFor(input: 50)
        XCTAssertEqual(midOutput, 50, accuracy: 0.01)
        
        // Test quarter points
        let quarterOutput = curve.outputFor(input: 25)
        XCTAssertEqual(quarterOutput, 25, accuracy: 0.01)
        
        let threeQuarterOutput = curve.outputFor(input: 75)
        XCTAssertEqual(threeQuarterOutput, 75, accuracy: 0.01)
    }
    
    func testBoundaryConditions() {
        let curve = ThrottleCurve()
        
        // Below minimum
        XCTAssertEqual(curve.outputFor(input: -10), 0)
        
        // Above maximum
        XCTAssertEqual(curve.outputFor(input: 110), 100)
        
        // Exactly at boundaries
        XCTAssertEqual(curve.outputFor(input: 0), 0)
        XCTAssertEqual(curve.outputFor(input: 100), 100)
    }
    
    func testMultiPointCurve() {
        let points = [
            ThrottleCurvePoint(inputPercent: 0, outputPercent: 0),
            ThrottleCurvePoint(inputPercent: 50, outputPercent: 80),
            ThrottleCurvePoint(inputPercent: 100, outputPercent: 100)
        ]
        let curve = ThrottleCurve(points: points, name: "Test")
        
        // Before first point
        XCTAssertEqual(curve.outputFor(input: 25), 0)
        
        // Between first and second point (should interpolate)
        let midOutput = curve.outputFor(input: 25)
        XCTAssertEqual(midOutput, 40, accuracy: 0.01) // Linear interpolation: 0 + (25/50) * 80 = 40
        
        // At second point
        XCTAssertEqual(curve.outputFor(input: 50), 80, accuracy: 0.01)
        
        // Between second and third point
        let threeQuarterOutput = curve.outputFor(input: 75)
        XCTAssertEqual(threeQuarterOutput, 90, accuracy: 0.01) // Linear interpolation: 80 + (25/50) * 20 = 90
        
        // After last point
        XCTAssertEqual(curve.outputFor(input: 100), 100)
    }
    
    func testAggressivePreset() {
        let curve = ThrottleCurve.aggressiveCurve()
        
        XCTAssertEqual(curve.name, "Aggressive")
        XCTAssertEqual(curve.points.count, 4)
        
        // Check that aggressive curve has higher output at low input
        let lowInputOutput = curve.outputFor(input: 30)
        XCTAssertGreaterThan(lowInputOutput, 30) // Should be more than linear
    }
    
    func testProgressivePreset() {
        let curve = ThrottleCurve.progressiveCurve()
        
        XCTAssertEqual(curve.name, "Progressive")
        XCTAssertEqual(curve.points.count, 4)
        
        // Check that progressive curve has lower output at low input
        let lowInputOutput = curve.outputFor(input: 50)
        XCTAssertLessThan(lowInputOutput, 50) // Should be less than linear
    }
    
    func testDigitalPreset() {
        let curve = ThrottleCurve.digitalCurve()
        
        XCTAssertEqual(curve.name, "Digital")
        XCTAssertEqual(curve.points.count, 3)
        
        // At 50% input, should jump to 100% output
        XCTAssertEqual(curve.outputFor(input: 50), 100)
    }
    
    func testAddPoint() {
        var curve = ThrottleCurve()
        
        curve.addPoint(inputPercent: 50, outputPercent: 75)
        
        XCTAssertEqual(curve.points.count, 3)
        
        // Verify sorting
        XCTAssertEqual(curve.points[0].inputPercent, 0)
        XCTAssertEqual(curve.points[1].inputPercent, 50)
        XCTAssertEqual(curve.points[2].inputPercent, 100)
    }
    
    func testRemovePoint() {
        var curve = ThrottleCurve()
        let pointToRemove = curve.points[1]
        
        curve.removePoint(id: pointToRemove.id)
        
        XCTAssertEqual(curve.points.count, 2)
        
        // Should fall back to default points
        XCTAssertEqual(curve.points.count, 2)
    }
    
    func testMovePoint() {
        var curve = ThrottleCurve()
        let pointToMove = curve.points[1]
        
        curve.movePoint(id: pointToMove.id, inputPercent: 75, outputPercent: 85)
        
        // Find the moved point
        let movedPoint = curve.points.first { $0.id == pointToMove.id }
        XCTAssertNotNil(movedPoint)
        XCTAssertEqual(movedPoint?.inputPercent, 75)
        XCTAssertEqual(movedPoint?.outputPercent, 85)
    }
    
    func testSamplePoints() {
        let curve = ThrottleCurve()
        let samples = curve.samplePoints(count: 11)
        
        XCTAssertEqual(samples.count, 11)
        XCTAssertEqual(samples[0].input, 0)
        XCTAssertEqual(samples[10].input, 100)
        
        // Check that samples follow the curve
        for sample in samples {
            let expectedOutput = curve.outputFor(input: sample.input)
            XCTAssertEqual(sample.output, expectedOutput, accuracy: 0.01)
        }
    }
    
    func testJSONSerialization() throws {
        let originalCurve = ThrottleCurve.aggressiveCurve()
        
        // Encode to JSON
        let jsonData = try JSONEncoder().encode(originalCurve)
        let jsonDict = originalCurve.toJSON()
        
        // Verify JSON structure
        XCTAssertNotNil(jsonDict["name"])
        XCTAssertNotNil(jsonDict["points"])
        
        // Decode from JSON
        let decodedCurve = try JSONDecoder().decode(ThrottleCurve.self, from: jsonData)
        
        XCTAssertEqual(decodedCurve.name, originalCurve.name)
        XCTAssertEqual(decodedCurve.points.count, originalCurve.points.count)
        
        for (original, decoded) in zip(originalCurve.points, decodedCurve.points) {
            XCTAssertEqual(original.inputPercent, decoded.inputPercent)
            XCTAssertEqual(original.outputPercent, decoded.outputPercent)
        }
    }
    
    func testFromJSON() {
        let json: [String: Any] = [
            "name": "Test Curve",
            "points": [
                ["input": 0, "output": 0],
                ["input": 50, "output": 60],
                ["input": 100, "output": 100]
            ]
        ]
        
        let curve = ThrottleCurve.fromJSON(json)
        
        XCTAssertNotNil(curve)
        XCTAssertEqual(curve?.name, "Test Curve")
        XCTAssertEqual(curve?.points.count, 3)
    }
    
    func testInvalidJSON() {
        let invalidJSON: [String: Any] = [
            "name": "Invalid",
            "points": [] // Too few points
        ]
        
        let curve = ThrottleCurve.fromJSON(invalidJSON)
        
        XCTAssertNil(curve)
    }
    
    // MARK: - View Model Tests
    
    func testViewModelInitialState() {
        XCTAssertEqual(viewModel.curveName(), "Linear")
        XCTAssertEqual(viewModel.curve.points.count, 2)
        XCTAssertNil(viewModel.selectedPointId)
    }
    
    func testViewModelAddPoint() {
        viewModel.addPoint(inputPercent: 50, outputPercent: 75)
        
        XCTAssertEqual(viewModel.curve.points.count, 3)
    }
    
    func testViewModelRemovePoint() {
        let pointToRemove = viewModel.curve.points.last!
        viewModel.removePoint(id: pointToRemove.id)
        
        XCTAssertEqual(viewModel.curve.points.count, 2)
    }
    
    func testViewModelApplyPreset() {
        viewModel.applyPreset(ThrottleCurve.aggressiveCurve())
        
        XCTAssertEqual(viewModel.curveName(), "Aggressive")
        XCTAssertEqual(viewModel.curve.points.count, 4)
    }
    
    func testViewModelSetCurveName() {
        viewModel.setCurveName("Custom Curve")
        
        XCTAssertEqual(viewModel.curveName(), "Custom Curve")
    }
    
    func testViewModelExportToJSON() {
        let json = viewModel.exportToJSON()
        
        XCTAssertNotNil(json["name"])
        XCTAssertNotNil(json["points"])
    }
    
    func testDragStateManagement() {
        let pointId = viewModel.curve.points[0].id
        
        // Start dragging
        viewModel.startDragging(pointId: pointId)
        XCTAssertEqual(viewModel.selectedPointId, pointId)
        
        // Update drag
        viewModel.updateDrag(inputPercent: 25, outputPercent: 30)
        
        // End dragging
        viewModel.endDragging()
        XCTAssertNil(viewModel.selectedPointId)
    }
}