package com.esctuner.models

import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/**
 * A single control point on the throttle curve
 */
data class ThrottleCurvePoint(
    val id: String = UUID.randomUUID().toString(),
    var inputPercent: Double,
    var outputPercent: Double
) {
    init {
        inputPercent = inputPercent.coerceIn(0.0, 100.0)
        outputPercent = outputPercent.coerceIn(0.0, 100.0)
    }
}

/**
 * A throttle curve representing input-to-output mapping
 */
data class ThrottleCurve(
    var points: MutableList<ThrottleCurvePoint> = defaultPoints().toMutableList(),
    var name: String = "Linear"
) {
    init {
        points.sortBy { it.inputPercent }
    }
    
    companion object {
        /**
         * Default linear curve: (0,0), (100,100)
         */
        fun defaultPoints(): List<ThrottleCurvePoint> = listOf(
            ThrottleCurvePoint(inputPercent = 0.0, outputPercent = 0.0),
            ThrottleCurvePoint(inputPercent = 100.0, outputPercent = 100.0)
        )
        
        /**
         * Preset: aggressive curve for racing
         */
        fun aggressiveCurve(): ThrottleCurve = ThrottleCurve(
            points = mutableListOf(
                ThrottleCurvePoint(inputPercent = 0.0, outputPercent = 0.0),
                ThrottleCurvePoint(inputPercent = 30.0, outputPercent = 60.0),
                ThrottleCurvePoint(inputPercent = 70.0, outputPercent = 90.0),
                ThrottleCurvePoint(inputPercent = 100.0, outputPercent = 100.0)
            ),
            name = "Aggressive"
        )
        
        /**
         * Preset: progressive curve for crawling
         */
        fun progressiveCurve(): ThrottleCurve = ThrottleCurve(
            points = mutableListOf(
                ThrottleCurvePoint(inputPercent = 0.0, outputPercent = 0.0),
                ThrottleCurvePoint(inputPercent = 50.0, outputPercent = 25.0),
                ThrottleCurvePoint(inputPercent = 80.0, outputPercent = 60.0),
                ThrottleCurvePoint(inputPercent = 100.0, outputPercent = 100.0)
            ),
            name = "Progressive"
        )
        
        /**
         * Preset: digital curve for straight response
         */
        fun digitalCurve(): ThrottleCurve = ThrottleCurve(
            points = mutableListOf(
                ThrottleCurvePoint(inputPercent = 0.0, outputPercent = 0.0),
                ThrottleCurvePoint(inputPercent = 50.0, outputPercent = 100.0),
                ThrottleCurvePoint(inputPercent = 100.0, outputPercent = 100.0)
            ),
            name = "Digital"
        )
    }
    
    /**
     * Calculate output percentage for a given input percentage
     * Uses linear interpolation between control points
     */
    fun outputFor(inputPercent: Double): Double {
        val clampedInput = inputPercent.coerceIn(0.0, 100.0)
        
        if (points.isEmpty()) return 0.0
        
        val first = points.first()
        if (clampedInput <= first.inputPercent) {
            return first.outputPercent
        }
        
        val last = points.last()
        if (clampedInput >= last.inputPercent) {
            return last.outputPercent
        }
        
        // Find the two points that bracket the input
        for (i in 0 until points.size - 1) {
            val p1 = points[i]
            val p2 = points[i + 1]
            
            if (clampedInput >= p1.inputPercent && clampedInput <= p2.inputPercent) {
                val inputRange = p2.inputPercent - p1.inputPercent
                val outputRange = p2.outputPercent - p1.outputPercent
                
                if (inputRange == 0.0) {
                    return p2.outputPercent
                }
                
                val progress = (clampedInput - p1.inputPercent) / inputRange
                return p1.outputPercent + (progress * outputRange)
            }
        }
        
        return 0.0
    }
    
    /**
     * Sample the curve at regular intervals for rendering
     */
    fun samplePoints(count: Int = 50): List<Pair<Double, Double>> {
        if (count <= 1) return listOf(0.0 to 0.0)
        
        val step = 100.0 / (count - 1)
        return (0 until count).map { i ->
            val input = i * step
            input to outputFor(input)
        }
    }
    
    /**
     * Add a new control point
     */
    fun addPoint(inputPercent: Double, outputPercent: Double) {
        val newPoint = ThrottleCurvePoint(inputPercent = inputPercent, outputPercent = outputPercent)
        points.add(newPoint)
        points.sortBy { it.inputPercent }
    }
    
    /**
     * Remove a control point by ID
     */
    fun removePoint(id: String) {
        points.removeAll { it.id == id }
        // Ensure minimum 2 points
        if (points.size < 2) {
            points = defaultPoints().toMutableList()
        }
    }
    
    /**
     * Move an existing point to new position
     */
    fun movePoint(id: String, inputPercent: Double, outputPercent: Double) {
        val index = points.indexOfFirst { it.id == id }
        if (index == -1) return
        
        points[index] = points[index].copy(
            inputPercent = inputPercent.coerceIn(0.0, 100.0),
            outputPercent = outputPercent.coerceIn(0.0, 100.0)
        )
        
        // Re-sort after move
        points.sortBy { it.inputPercent }
    }
    
    /**
     * Export curve to JSON representation
     */
    fun toJSON(): JSONObject {
        val json = JSONObject()
        json.put("name", name)
        
        val pointsArray = JSONArray()
        points.forEach { point ->
            val pointJson = JSONObject()
            pointJson.put("input", point.inputPercent)
            pointJson.put("output", point.outputPercent)
            pointsArray.put(pointJson)
        }
        
        json.put("points", pointsArray)
        return json
    }
    
    /**
     * Export curve to pretty-printed JSON string
     */
    fun toPrettyJSON(): String {
        return toJSON().toString(2)
    }
    
    companion object Json {
        /**
         * Import curve from JSON representation
         */
        fun fromJSON(json: JSONObject): ThrottleCurve? {
            val name = json.optString("name", null) ?: return null
            val pointsArray = json.optJSONArray("points") ?: return null
            
            val points = mutableListOf<ThrottleCurvePoint>()
            for (i in 0 until pointsArray.length()) {
                val pointJson = pointsArray.optJSONObject(i) ?: continue
                val input = pointJson.optDouble("input", Double.NaN)
                val output = pointJson.optDouble("output", Double.NaN)
                
                if (input.isNaN() || output.isNaN()) continue
                
                points.add(ThrottleCurvePoint(inputPercent = input, outputPercent = output))
            }
            
            if (points.size < 2) return null
            
            return ThrottleCurve(points = points, name = name)
        }
    }
}