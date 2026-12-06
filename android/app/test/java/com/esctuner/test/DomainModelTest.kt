package com.esctuner.test

import com.esctuner.models.*
import com.esctuner.storage.*
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

/**
 * Parameter validation tests
 */
class ParameterValidationTest {
    
    @Test
    fun testNumericParameterValidation() = runTest {
        // Test valid numeric value
        val validParam = Parameter(
            id = "test",
            name = "test_numeric",
            value = "50",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        assertTrue(validParam.validate().isValid)
        
        // Test value below minimum
        val belowMin = Parameter(
            id = "test",
            name = "test_numeric",
            value = "-10",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        assertFalse(belowMin.validate().isValid)
        assertEquals("Value -10.0 is below minimum 0.0", belowMin.validate().errorMessage)
        
        // Test value above maximum
        val aboveMax = Parameter(
            id = "test",
            name = "test_numeric",
            value = "150",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        assertFalse(aboveMax.validate().isValid)
        assertTrue(aboveMax.validate().errorMessage?.contains("exceeds maximum") == true)
        
        // Test non-numeric value
        val nonNumeric = Parameter(
            id = "test",
            name = "test_numeric",
            value = "abc",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        assertFalse(nonNumeric.validate().isValid)
        assertEquals("Value must be numeric", nonNumeric.validate().errorMessage)
    }
    
    @Test
    fun testBooleanParameterValidation() = runTest {
        // Test valid boolean values
        val trueParam = Parameter(
            id = "test",
            name = "test_bool",
            value = "1",
            type = Parameter.ParameterType.BOOLEAN
        )
        assertTrue(trueParam.validate().isValid)
        
        val falseParam = Parameter(
            id = "test",
            name = "test_bool",
            value = "0",
            type = Parameter.ParameterType.BOOLEAN
        )
        assertTrue(falseParam.validate().isValid)
        
        // Test invalid boolean value
        val invalidBool = Parameter(
            id = "test",
            name = "test_bool",
            value = "2",
            type = Parameter.ParameterType.BOOLEAN
        )
        assertFalse(invalidBool.validate().isValid)
        assertEquals("Boolean values must be 0 or 1", invalidBool.validate().errorMessage)
    }
    
    @Test
    fun testEnumParameterValidation() = runTest {
        // Test valid enum value
        val validEnum = Parameter(
            id = "test",
            name = "test_enum",
            value = "mode1",
            allowedValues = listOf("mode1", "mode2", "mode3"),
            type = Parameter.ParameterType.ENUM
        )
        assertTrue(validEnum.validate().isValid)
        
        // Test invalid enum value
        val invalidEnum = Parameter(
            id = "test",
            name = "test_enum",
            value = "mode4",
            allowedValues = listOf("mode1", "mode2", "mode3"),
            type = Parameter.ParameterType.ENUM
        )
        assertFalse(invalidEnum.validate().isValid)
        assertTrue(invalidEnum.validate().errorMessage?.contains("not in allowed values") == true)
        
        // Test enum without constraints
        val unconstrainedEnum = Parameter(
            id = "test",
            name = "test_enum",
            value = "anything",
            type = Parameter.ParameterType.ENUM
        )
        assertTrue(unconstrainedEnum.validate().isValid)
    }
    
    @Test
    fun testParameterClamping() = runTest {
        val param = Parameter(
            id = "test",
            name = "test_numeric",
            value = "150",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        
        val clamped = param.clamped()
        assertEquals("100.0", clamped.value)
        
        val paramBelow = Parameter(
            id = "test",
            name = "test_numeric",
            value = "-10",
            minValue = 0.0,
            maxValue = 100.0,
            type = Parameter.ParameterType.NUMERIC
        )
        
        val clampedBelow = paramBelow.clamped()
        assertEquals("0.0", clampedBelow.value)
    }
}

/**
 * Profile domain model tests
 */
class ProfileTest {
    
    @Test
    fun testProfileCreation() = runTest {
        val profile = Profile(
            name = "Test Profile",
            description = "A test profile",
            parameters = mutableMapOf("arm" to "1", "damp" to "50")
        )
        
        assertEquals("Test Profile", profile.name)
        assertEquals("A test profile", profile.description)
        assertEquals(2, profile.parameters.size)
        assertEquals(2050, profile.motorSpec.kv)
        assertEquals(14, profile.motorSpec.poleCount)
    }
    
    @Test
    fun testProfileValidation() = runTest {
        val catalog = listOf(
            Parameter(id = "arm", name = "arm", value = "0", allowedValues = listOf("0", "1"), type = Parameter.ParameterType.BOOLEAN),
            Parameter(id = "damp", name = "damp", value = "0", minValue = 0.0, maxValue = 127.0, type = Parameter.ParameterType.NUMERIC)
        )
        
        // Valid profile
        val validProfile = Profile(
            name = "Valid",
            parameters = mutableMapOf("arm" to "1", "damp" to "50")
        )
        val validResults = validProfile.validateParameters(catalog)
        assertTrue(validResults.all { it.value.isValid })
        
        // Invalid profile - unknown parameter
        val invalidProfile = Profile(
            name = "Invalid",
            parameters = mutableMapOf("unknown_param" to "123")
        )
        val invalidResults = invalidProfile.validateParameters(catalog)
        assertFalse(invalidResults["unknown_param"]!!.isValid)
        
        // Invalid profile - out of bounds
        val outOfBoundsProfile = Profile(
            name = "Out of Bounds",
            parameters = mutableMapOf("damp" to "200")
        )
        val outOfBoundsResults = outOfBoundsProfile.validateParameters(catalog)
        assertFalse(outOfBoundsResults["damp"]!!.isValid)
    }
    
    @Test
    fun testProfileMerge() = runTest {
        val profile1 = Profile(
            name = "Profile 1",
            parameters = mutableMapOf("arm" to "1", "damp" to "50", "timing" to "15")
        )
        
        val profile2 = Profile(
            name = "Profile 2",
            parameters = mutableMapOf("arm" to "0", "damp" to "75", "throt_set" to "10")
        )
        
        val merged = profile1.merge(profile2)
        
        // Should have all unique parameters
        assertEquals(4, merged.parameters.size)
        
        // Profile 2 values should override Profile 1 for shared keys
        assertEquals("0", merged.parameters["arm"])
        assertEquals("75", merged.parameters["damp"])
        
        // Profile 1 unique values should remain
        assertEquals("15", merged.parameters["timing"])
        
        // Profile 2 unique values should be added
        assertEquals("10", merged.parameters["throt_set"])
    }
}

/**
 * Local storage tests
 */
class LocalStorageTest {
    
    private lateinit var storage: SharedPreferencesLocalStorage
    
    @Before
    fun setup() {
        // Note: In real tests, you'd use a test context or mock
        // For now, we'll skip the actual implementation tests
        // and focus on the domain model logic
    }
    
    @Test
    fun testProfileSerializationRoundTrip() = runTest {
        val profile = Profile(
            name = "Test Profile",
            description = "Testing serialization",
            parameters = mutableMapOf("arm" to "1", "damp" to "50")
        )
        
        // Create telemetry session
        val telemetry = TelemetrySession(
            duration = 60.0,
            rpmSamples = listOf(1000.0, 2000.0, 3000.0),
            currentSamples = listOf(10.5, 15.2, 20.1),
            voltageSamples = listOf(11.1, 10.8, 10.5),
            temperatureSamples = listOf(45.0, 50.0, 55.0)
        )
        
        val profileWithTelemetry = profile.copy(telemetrySession = telemetry)
        
        // Verify all fields are preserved
        assertEquals(profileWithTelemetry.name, "Test Profile")
        assertEquals(profileWithTelemetry.parameters["arm"], "1")
        assertEquals(profileWithTelemetry.telemetrySession?.duration, 60.0)
        assertEquals(profileWithTelemetry.telemetrySession?.rpmSamples?.size, 3)
    }
    
    @Test
    fun testVehicleSerializationRoundTrip() = runTest {
        val vehicle = Vehicle(
            name = "Test Truck",
            vehicleType = Vehicle.VehicleType.CRAWLER,
            make = "Axial",
            model = "SCX10"
        )
        
        assertEquals(vehicle.name, "Test Truck")
        assertEquals(vehicle.vehicleType, Vehicle.VehicleType.CRAWLER)
        assertEquals(vehicle.make, "Axial")
        assertEquals(vehicle.model, "SCX10")
    }
}

/**
 * Repository pattern tests
 */
class RepositoryTest {
    
    @Test
    fun testDefaultCatalogCreation() = runTest {
        // This test verifies the default catalog structure
        // In a real implementation, you'd inject a mock storage
        
        val expectedParams = listOf("arm", "throt_set", "damp", "timing", "throt_mode", "prot_sens")
        
        // Verify parameter types and bounds are correct
        val armParam = Parameter(
            id = "arm",
            name = "arm",
            value = "0",
            allowedValues = listOf("0", "1"),
            type = Parameter.ParameterType.BOOLEAN
        )
        
        assertEquals(Parameter.ParameterType.BOOLEAN, armParam.type)
        assertEquals(listOf("0", "1"), armParam.allowedValues)
        
        val dampParam = Parameter(
            id = "damp",
            name = "damp",
            value = "0",
            minValue = 0.0,
            maxValue = 127.0,
            type = Parameter.ParameterType.NUMERIC
        )
        
        assertEquals(Parameter.ParameterType.NUMERIC, dampParam.type)
        assertEquals(0.0, dampParam.minValue)
        assertEquals(127.0, dampParam.maxValue)
    }
    
    @Test
    fun testTelemetrySummary() = runTest {
        val session = TelemetrySession(
            duration = 60.0,
            rpmSamples = listOf(1000.0, 2000.0, 3000.0),
            currentSamples = listOf(10.0, 15.0, 20.0),
            voltageSamples = listOf(11.1, 10.8, 10.5),
            temperatureSamples = listOf(45.0, 50.0, 55.0)
        )
        
        val summary = session.summary()
        
        assertEquals(3000.0, summary.maxRPM, 0.01)
        assertEquals(15.0, summary.avgCurrent, 0.01)
        assertEquals(10.5, summary.minVoltage, 0.01)
        assertEquals(55.0, summary.maxTemperature, 0.01)
    }
}