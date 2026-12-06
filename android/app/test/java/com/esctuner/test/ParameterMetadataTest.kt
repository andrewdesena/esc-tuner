package com.esctuner.test

import com.esctuner.network.Parameter
import com.esctuner.network.ParameterBounds
import com.esctuner.network.ParameterMetadata
import org.junit.Assert.*
import org.junit.Test

class ParameterMetadataTest {
    
    @Test
    fun testParameterDescriptions() {
        // Test that all known parameters have descriptions
        val knownParameters = listOf(
            "arm", "throt_set", "damp", "revdir", "brushed",
            "throt_mode", "throt_rev", "throt_ztc", "throt_cal",
            "input_mode", "telem_mode", "prot_sens", "bec",
            "timing", "sine_range", "sine_power", "freq_min",
            "duty_spup", "duty_ramp", "music", "volume"
        )
        
        for (param in knownParameters) {
            val description = ParameterMetadata.getDescription(param)
            assertNotNull("Parameter '$param' should have a description", description)
            assertTrue("Description for '$param' should not be empty", 
                      description!!.isNotEmpty())
        }
    }
    
    @Test
    fun testUnknownParameterHasNoDescription() {
        val description = ParameterMetadata.getDescription("unknown_param")
        assertNull("Unknown parameter should not have a description", description)
    }
    
    @Test
    fun testParameterBounds() {
        // Test numeric parameters have bounds
        val numericParams = listOf(
            "throt_set", "timing", "sine_range", "sine_power",
            "freq_min", "duty_spup", "duty_ramp", "volume"
        )
        
        for (param in numericParams) {
            val bounds = ParameterMetadata.getBounds(param)
            assertNotNull("Parameter '$param' should have bounds", bounds)
            
            // Verify bounds are valid numbers
            val min = bounds!!.min.toIntOrNull()
            val max = bounds.max.toIntOrNull()
            
            assertNotNull("Min bound for '$param' should be a valid number", min)
            assertNotNull("Max bound for '$param' should be a valid number", max)
            
            // Verify min <= max
            assertTrue("Min should be <= max for '$param'", min!! <= max!!)
        }
    }
    
    @Test
    fun testBooleanParametersHaveNoBounds() {
        val booleanParams = listOf("arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal")
        
        for (param in booleanParams) {
            val bounds = ParameterMetadata.getBounds(param)
            assertNull("Boolean parameter '$param' should not have bounds", bounds)
        }
    }
    
    @Test
    fun testEnumParametersHaveEnumValues() {
        val enumParams = listOf(
            "arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal",
            "throt_mode", "throt_rev", "input_mode", "telem_mode", "bec", "duty_lock"
        )
        
        for (param in enumParams) {
            val enumValues = ParameterMetadata.getEnumValues(param)
            assertTrue("Enum parameter '$param' should have enum values", 
                      enumValues.isNotEmpty())
        }
    }
    
    @Test
    fun testThrottleModeEnumValues() {
        val enumValues = ParameterMetadata.getEnumValues("throt_mode")
        assertEquals(listOf("0", "1", "2", "3", "4", "5", "6", "7"), enumValues)
    }
    
    @Test
    fun testBecEnumValues() {
        val enumValues = ParameterMetadata.getEnumValues("bec")
        assertEquals(listOf("0", "1", "2", "3", "4"), enumValues)
    }
    
    @Test
    fun testNumericParametersHaveNoEnumValues() {
        val numericParams = listOf("throt_set", "timing", "sine_range", "freq_min")
        
        for (param in numericParams) {
            val enumValues = ParameterMetadata.getEnumValues(param)
            assertTrue("Numeric parameter '$param' should not have enum values", 
                      enumValues.isEmpty())
        }
    }
    
    @Test
    fun testUnknownParameterHasNoEnumValues() {
        val enumValues = ParameterMetadata.getEnumValues("unknown_param")
        assertTrue("Unknown parameter should not have enum values", enumValues.isEmpty())
    }
}

class ParameterModelTest {
    
    @Test
    fun testParameterCreation() {
        val param = Parameter(
            id = "test",
            name = "test_param",
            value = "42",
            description = "Test parameter",
            category = Parameter.ParameterCategory.BASIC,
            bounds = ParameterBounds("0", "100"),
            enumValues = emptyList()
        )
        
        assertEquals("test", param.id)
        assertEquals("test_param", param.name)
        assertEquals("42", param.value)
        assertEquals("Test parameter", param.description)
        assertEquals(Parameter.ParameterCategory.BASIC, param.category)
        assertEquals("0", param.bounds?.min)
        assertEquals("100", param.bounds?.max)
        assertTrue(param.enumValues.isEmpty())
    }
    
    @Test
    fun testParameterWithEnumValues() {
        val param = Parameter(
            id = "throt_mode",
            name = "throt_mode",
            value = "2",
            description = "Throttle mode",
            category = Parameter.ParameterCategory.THROTTLE,
            bounds = null,
            enumValues = listOf("0", "1", "2", "3", "4", "5", "6", "7")
        )
        
        assertEquals(8, param.enumValues.size)
        assertTrue(param.enumValues.contains("2"))
    }
    
    @Test
    fun testParameterCopy() {
        val original = Parameter(
            id = "test",
            name = "test",
            value = "1",
            description = null,
            category = Parameter.ParameterCategory.BASIC
        )
        
        val modified = original.copy(value = "2")
        
        assertEquals("1", original.value)
        assertEquals("2", modified.value)
        assertEquals(original.id, modified.id)
        assertEquals(original.name, modified.name)
    }
}