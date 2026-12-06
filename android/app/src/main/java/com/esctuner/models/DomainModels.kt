package com.esctuner.models

import java.util.UUID

// MARK: - Parameter Domain Model

/**
 * A single configurable ESC parameter with validation bounds
 */
data class Parameter(
    val id: String,
    val name: String,
    var value: String,
    val description: String? = null,
    val category: ParameterCategory = ParameterCategory.ADVANCED,
    val minValue: Double? = null,
    val maxValue: Double? = null,
    val allowedValues: List<String>? = null,
    val type: ParameterType = ParameterType.STRING
) {
    enum class ParameterCategory {
        BASIC,
        THROTTLE,
        PROTECTION,
        TIMING,
        TELEMETRY,
        ADVANCED
    }
    
    enum class ParameterType {
        NUMERIC,
        BOOLEAN,
        ENUM,
        STRING
    }
    
    /**
     * Validate the current value against bounds and allowed values
     */
    fun validate(): ValidationResult {
        return when (type) {
            ParameterType.NUMERIC -> {
                val numValue = value.toDoubleOrNull()
                    ?: return ValidationResult.Invalid("Value must be numeric")
                
                minValue?.let { min ->
                    if (numValue < min) {
                        return ValidationResult.Invalid("Value $numValue is below minimum $min")
                    }
                }
                
                maxValue?.let { max ->
                    if (numValue > max) {
                        return ValidationResult.Invalid("Value $numValue exceeds maximum $max")
                    }
                }
                
                ValidationResult.Valid
            }
            
            ParameterType.BOOLEAN -> {
                if (value != "0" && value != "1") {
                    ValidationResult.Invalid("Boolean values must be 0 or 1")
                } else {
                    ValidationResult.Valid
                }
            }
            
            ParameterType.ENUM -> {
                val allowed = allowedValues
                if (allowed == null) {
                    ValidationResult.Valid // No enum constraints
                } else if (!allowed.contains(value)) {
                    ValidationResult.Invalid("Value '$value' not in allowed values: ${allowed.joinToString(", ")}")
                } else {
                    ValidationResult.Valid
                }
            }
            
            ParameterType.STRING -> ValidationResult.Valid
        }
    }
    
    /**
     * Clamp numeric value to bounds
     */
    fun clamped(): Parameter {
        if (type != ParameterType.NUMERIC) return this
        
        val numValue = value.toDoubleOrNull() ?: return this
        var clampedValue = numValue
        
        minValue?.let { min ->
            clampedValue = maxOf(min, clampedValue)
        }
        
        maxValue?.let { max ->
            clampedValue = minOf(max, clampedValue)
        }
        
        return copy(value = clampedValue.toString())
    }
}

sealed class ValidationResult {
    object Valid : ValidationResult()
    data class Invalid(val message: String) : ValidationResult()
    
    val isValid: Boolean
        get() = this is Valid
    
    val errorMessage: String?
        get() = (this as? Invalid)?.message
}

// MARK: - Vehicle Domain Model

/**
 * A physical RC vehicle in the user's garage
 */
data class Vehicle(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val vehicleType: VehicleType,
    val make: String? = null,
    val model: String? = null,
    val profiles: MutableList<String> = mutableListOf(), // List of profile IDs
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
) {
    enum class VehicleType {
        CRAWLER,
        BASHER,
        DRIFT,
        STREET,
        RACE,
        OTHER
    }
}

// MARK: - Profile Domain Model

/**
 * A saved tune configuration for a vehicle
 */
data class Profile(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val description: String = "",
    val motorSpec: MotorSpec = MotorSpec(),
    val vehicleId: String? = null,
    val parameters: MutableMap<String, String> = mutableMapOf(),
    val telemetrySession: TelemetrySession? = null,
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
) {
    data class MotorSpec(
        val kv: Int = 2050,
        val poleCount: Int = 14
    )
    
    /**
     * Validate all parameters in this profile
     */
    fun validateParameters(catalog: List<Parameter>): Map<String, ValidationResult> {
        val results = mutableMapOf<String, ValidationResult>()
        
        for ((name, value) in parameters) {
            val param = catalog.find { it.name == name }
                ?: run {
                    results[name] = ValidationResult.Invalid("Unknown parameter: $name")
                    continue
                }
            
            val paramCopy = param.copy(value = value)
            results[name] = paramCopy.validate()
        }
        
        return results
    }
    
    /**
     * Merge parameters from another profile (takes values from 'other' if they exist)
     */
    fun merge(other: Profile): Profile {
        val mergedParams = parameters.toMutableMap()
        mergedParams.putAll(other.parameters)
        
        return copy(
            parameters = mergedParams,
            updatedAt = System.currentTimeMillis()
        )
    }
}

// MARK: - Telemetry Domain Model

/**
 * A recorded telemetry session
 */
data class TelemetrySession(
    val id: String = UUID.randomUUID().toString(),
    val timestamp: Long = System.currentTimeMillis(),
    val duration: Double, // seconds
    val rpmSamples: List<Double> = emptyList(),
    val currentSamples: List<Double> = emptyList(),
    val voltageSamples: List<Double> = emptyList(),
    val temperatureSamples: List<Double> = emptyList()
) {
    /**
     * Get summary statistics
     */
    fun summary(): TelemetrySummary {
        return TelemetrySummary(
            maxRPM = rpmSamples.maxOrNull() ?: 0.0,
            avgCurrent = if (currentSamples.isEmpty()) 0.0 else currentSamples.average(),
            minVoltage = voltageSamples.minOrNull() ?: 0.0,
            maxTemperature = temperatureSamples.maxOrNull() ?: 0.0
        )
    }
}

data class TelemetrySummary(
    val maxRPM: Double,
    val avgCurrent: Double,
    val minVoltage: Double,
    val maxTemperature: Double
)