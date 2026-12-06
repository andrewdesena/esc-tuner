package com.esctuner.models

import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.json.JSONObject

/**
 * Unit tests for ThrottleCurve model
 */
class ThrottleCurveTest {
    
    private lateinit var viewModel: ThrottleCurveViewModel
    
    @Before
    fun setUp() {
        viewModel = ThrottleCurveViewModel()
    }
    
    // MARK: - ThrottleCurve Model Tests
    
    @Test
    fun testDefaultCurve() {
        val curve = ThrottleCurve()
        
        assertEquals(2, curve.points.size)
        assertEquals("Linear", curve.name)
        
        // Check default points
        assertEquals(0.0, curve.points[0].inputPercent, 0.01)
        assertEquals(0.0, curve.points[0].outputPercent, 0.01)
        assertEquals(100.0, curve.points[1].inputPercent, 0.01)
        assertEquals(100.0, curve.points[1].outputPercent, 0.01)
    }
    
    @Test
    fun testLinearInterpolation() {
        val curve = ThrottleCurve()
        
        // Test midpoint
        val midOutput = curve.outputFor(50.0)
        assertEquals(50.0, midOutput, 0.01)
        
        // Test quarter points
        val quarterOutput = curve.outputFor(25.0)
        assertEquals(25.0, quarterOutput, 0.01)
        
        val threeQuarterOutput = curve.outputFor(75.0)
        assertEquals(75.0, threeQuarterOutput, 0.01)
    }
    
    @Test
    fun testBoundaryConditions() {
        val curve = ThrottleCurve()
        
        // Below minimum
        assertEquals(0.0, curve.outputFor(-10.0), 0.01)
        
        // Above maximum
        assertEquals(100.0, curve.outputFor(110.0), 0.01)
        
        // Exactly at boundaries
        assertEquals(0.0, curve.outputFor(0.0), 0.01)
        assertEquals(100.0, curve.outputFor(100.0), 0.01)
    }
    
    @Test
    fun testMultiPointCurve() {
        val points = mutableListOf(
            ThrottleCurvePoint(inputPercent = 0.0, outputPercent = 0.0),
            ThrottleCurvePoint(inputPercent = 50.0, outputPercent = 80.0),
            ThrottleCurvePoint(inputPercent = 100.0, outputPercent = 100.0)
        )
        val curve = ThrottleCurve(points = points, name = "Test")
        
        // Before first point
        assertEquals(0.0, curve.outputFor(25.0), 0.01)
        
        // Between first and second point (should interpolate)
        val midOutput = curve.outputFor(25.0)
        assertEquals(40.0, midOutput, 0.01) // Linear interpolation: 0 + (25/50) * 80 = 40
        
        // At second point
        assertEquals(80.0, curve.outputFor(50.0), 0.01)
        
        // Between second and third point
        val threeQuarterOutput = curve.outputFor(75.0)
        assertEquals(90.0, threeQuarterOutput, 0.01) // Linear interpolation: 80 + (25/50) * 20 = 90
        
        // After last point
        assertEquals(100.0, curve.outputFor(100.0), 0.01)
    }
    
    @Test
    fun testAggressivePreset() {
        val curve = ThrottleCurve.aggressiveCurve()
        
        assertEquals("Aggressive", curve.name)
        assertEquals(4, curve.points.size)
        
        // Check that aggressive curve has higher output at low input
        val lowInputOutput = curve.outputFor(30.0)
        assertTrue(lowInputOutput > 30.0) // Should be more than linear
    }
    
    @Test
    fun testProgressivePreset() {
        val curve = ThrottleCurve.progressiveCurve()
        
        assertEquals("Progressive", curve.name)
        assertEquals(4, curve.points.size)
        
        // Check that progressive curve has lower output at low input
        val lowInputOutput = curve.outputFor(50.0)
        assertTrue(lowInputOutput < 50.0) // Should be less than linear
    }
    
    @Test
    fun testDigitalPreset() {
        val curve = ThrottleCurve.digitalCurve()
        
        assertEquals("Digital", curve.name)
        assertEquals(3, curve.points.size)
        
        // At 50% input, should jump to 100% output
        assertEquals(100.0, curve.outputFor(50.0), 0.01)
    }
    
    @Test
    fun testAddPoint() {
        val curve = ThrottleCurve()
        
        curve.addPoint(50.0, 75.0)
        
        assertEquals(3, curve.points.size)
        
        // Verify sorting
        assertEquals(0.0, curve.points[0].inputPercent, 0.01)
        assertEquals(50.0, curve.points[1].inputPercent, 0.01)
        assertEquals(100.0, curve.points[2].inputPercent, 0.01)
    }
    
    @Test
    fun testRemovePoint() {
        val curve = ThrottleCurve()
        val pointToRemove = curve.points.last()
        
        curve.removePoint(pointToRemove.id)
        
        assertEquals(2, curve.points.size)
        
        // Should fall back to default points
        assertEquals(2, curve.points.size)
    }
    
    @Test
    fun testMovePoint() {
        val curve = ThrottleCurve()
        val pointToMove = curve.points[1]
        
        curve.movePoint(pointToMove.id, 75.0, 85.0)
        
        // Find the moved point
        val movedPoint = curve.points.find { it.id == pointToMove.id }
        assertNotNull(movedPoint)
        assertEquals(75.0, movedPoint!!.inputPercent, 0.01)
        assertEquals(85.0, movedPoint.outputPercent, 0.01)
    }
    
    @Test
    fun testSamplePoints() {
        val curve = ThrottleCurve()
        val samples = curve.samplePoints(11)
        
        assertEquals(11, samples.size)
        assertEquals(0.0, samples[0].first, 0.01)
        assertEquals(100.0, samples[10].first, 0.01)
        
        // Check that samples follow the curve
        for (sample in samples) {
            val expectedOutput = curve.outputFor(sample.first)
            assertEquals(expectedOutput, sample.second, 0.01)
        }
    }
    
    @Test
    fun testJSONSerialization() {
        val originalCurve = ThrottleCurve.aggressiveCurve()
        
        // Encode to JSON
        val json = originalCurve.toJSON()
        
        // Verify JSON structure
        assertNotNull(json.get("name"))
        assertNotNull(json.get("points"))
        
        // Decode from JSON
        val decodedCurve = ThrottleCurve.fromJSON(json)
        
        assertNotNull(decodedCurve)
        assertEquals(originalCurve.name, decodedCurve!!.name)
        assertEquals(originalCurve.points.size, decodedCurve.points.size)
        
        for ((original, decoded) in originalCurve.points.zip(decodedCurve.points)) {
            assertEquals(original.inputPercent, decoded.inputPercent, 0.01)
            assertEquals(original.outputPercent, decoded.outputPercent, 0.01)
        }
    }
    
    @Test
    fun testFromJSON() {
        val json = JSONObject()
        json.put("name", "Test Curve")
        
        val pointsArray = org.json.JSONArray()
        val point1 = JSONObject()
        point1.put("input", 0.0)
        point1.put("output", 0.0)
        pointsArray.put(point1)
        
        val point2 = JSONObject()
        point2.put("input", 50.0)
        point2.put("output", 60.0)
        pointsArray.put(point2)
        
        val point3 = JSONObject()
        point3.put("input", 100.0)
        point3.put("output", 100.0)
        pointsArray.put(point3)
        
        json.put("points", pointsArray)
        
        val curve = ThrottleCurve.fromJSON(json)
        
        assertNotNull(curve)
        assertEquals("Test Curve", curve!!.name)
        assertEquals(3, curve.points.size)
    }
    
    @Test
    fun testInvalidJSON() {
        val json = JSONObject()
        json.put("name", "Invalid")
        json.put("points", org.json.JSONArray()) // Too few points
        
        val curve = ThrottleCurve.fromJSON(json)
        
        assertNull(curve)
    }
    
    // MARK: - View Model Tests
    
    @Test
    fun testViewModelInitialState() {
        assertEquals("Linear", viewModel.curve.value.name)
        assertEquals(2, viewModel.curve.value.points.size)
        assertNull(viewModel.selectedPointId.value)
    }
    
    @Test
    fun testViewModelAddPoint() {
        viewModel.addPoint(50.0, 75.0)
        
        assertEquals(3, viewModel.curve.value.points.size)
    }
    
    @Test
    fun testViewModelDeletePoint() {
        val pointToDelete = viewModel.curve.value.points.last()
        viewModel.deletePoint(pointToDelete.id)
        
        assertEquals(2, viewModel.curve.value.points.size)
    }
    
    @Test
    fun testViewModelApplyPreset() {
        viewModel.applyPreset(ThrottleCurve.aggressiveCurve())
        
        assertEquals("Aggressive", viewModel.curve.value.name)
        assertEquals(4, viewModel.curve.value.points.size)
    }
    
    @Test
    fun testViewModelSelectPoint() {
        val pointId = viewModel.curve.value.points[0].id
        viewModel.selectPoint(pointId)
        
        assertEquals(pointId, viewModel.selectedPointId.value)
    }
    
    @Test
    fun testViewModelUpdatePointPosition() {
        val pointId = viewModel.curve.value.points[0].id
        viewModel.updatePointPosition(pointId, 25.0, 30.0)
        
        val updatedPoint = viewModel.curve.value.points.find { it.id == pointId }
        assertNotNull(updatedPoint)
        assertEquals(25.0, updatedPoint!!.inputPercent, 0.01)
        assertEquals(30.0, updatedPoint.outputPercent, 0.01)
    }
    
    @Test
    fun testViewModelExportToJSON() {
        viewModel.exportToJSON()
        
        val exportedJSON = viewModel.exportedJSON.value
        assertTrue(exportedJSON.contains("name"))
        assertTrue(exportedJSON.contains("points"))
    }
}