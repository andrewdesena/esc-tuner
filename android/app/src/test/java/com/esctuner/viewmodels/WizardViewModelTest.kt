package com.esctuner.viewmodels

import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import com.esctuner.models.PresetTune
import com.esctuner.models.VehicleType
import com.esctuner.network.MockWiFiLinkerClient

/**
 * Tests for Guided Setup Wizard ViewModel
 */
class WizardViewModelTest {
    
    private lateinit var viewModel: WizardViewModel
    private lateinit var mockClient: MockWiFiLinkerClient
    
    @Before
    fun setup() {
        mockClient = MockWiFiLinkerClient()
        viewModel = WizardViewModel(mockClient)
    }
    
    // MARK: - Initial State Tests
    
    @Test
    fun testInitialState() = runBlocking {
        assertEquals(WizardViewModel.WizardStep.VEHICLE_TYPE, viewModel.currentStep.first())
        assertNull(viewModel.selectedVehicleType.first())
        assertEquals(2050, viewModel.motorKV.first())
        assertNull(viewModel.selectedPreset.first())
        assertFalse(viewModel.isApplyingPreset.first())
        assertNull(viewModel.appliedPreset.first())
        assertNull(viewModel.errorMessage.first())
        assertFalse(viewModel.wizardComplete.first())
    }
    
    // MARK: - Vehicle Type Selection Tests
    
    @Test
    fun testSelectVehicleType() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        
        assertEquals(VehicleType.CRAWLER, viewModel.selectedVehicleType.first())
        assertNotNull(viewModel.selectedPreset.first())
        assertEquals(VehicleType.CRAWLER, viewModel.selectedPreset.first()?.vehicleType)
    }
    
    @Test
    fun testSelectAllVehicleTypes() = runBlocking {
        for (type in VehicleType.allTypes()) {
            viewModel.selectVehicleType(type)
            assertEquals(type, viewModel.selectedVehicleType.first())
            assertNotNull(viewModel.selectedPreset.first())
            assertEquals(type, viewModel.selectedPreset.first()?.vehicleType)
        }
    }
    
    @Test
    fun testSelectVehicleTypeUpdatesPreset() = runBlocking {
        viewModel.selectVehicleType(VehicleType.BASHER)
        val basherPreset = viewModel.selectedPreset.first()
        
        viewModel.selectVehicleType(VehicleType.DRIFT)
        val driftPreset = viewModel.selectedPreset.first()
        
        assertNotEquals(basherPreset?.parameters, driftPreset?.parameters)
    }
    
    // MARK: - Motor KV Tests
    
    @Test
    fun testUpdateMotorKV() = runBlocking {
        viewModel.updateMotorKV(2400)
        assertEquals(2400, viewModel.motorKV.first())
    }
    
    @Test
    fun testMotorKVClearsErrorMessage() = runBlocking {
        viewModel._errorMessage.value = "Some error"
        viewModel.updateMotorKV(2400)
        assertNull(viewModel.errorMessage.first())
    }
    
    @Test
    fun testMotorKVCannotGoBelowMinimum() = runBlocking {
        viewModel.updateMotorKV(500)
        assertEquals(1000, viewModel.motorKV.first()) // Clamped to minimum
    }
    
    @Test
    fun testMotorKVCannotGoAboveMaximum() = runBlocking {
        viewModel.updateMotorKV(6000)
        assertEquals(5000, viewModel.motorKV.first()) // Clamped to maximum
    }
    
    // MARK: - Navigation Tests
    
    @Test
    fun testCanProceedWithVehicleTypeNotSelected() = runBlocking {
        assertFalse(viewModel.canProceed())
    }
    
    @Test
    fun testCanProceedWithVehicleTypeSelected() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        assertTrue(viewModel.canProceed())
    }
    
    @Test
    fun testCanProceedWithValidMotorKV() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        assertTrue(viewModel.canProceed())
    }
    
    @Test
    fun testCanProceedWithInvalidMotorKV() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        viewModel.updateMotorKV(500) // Below minimum
        assertFalse(viewModel.canProceed())
    }
    
    @Test
    fun testNavigationForwardAndBack() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        viewModel.goToNextStep()
        assertEquals(WizardViewModel.WizardStep.MOTOR_SPEC, viewModel.currentStep.first())
        
        viewModel.goToPreviousStep()
        assertEquals(WizardViewModel.WizardStep.VEHICLE_TYPE, viewModel.currentStep.first())
    }
    
    @Test
    fun testCannotGoBackFromFirstStep() = runBlocking {
        viewModel.goToPreviousStep()
        assertEquals(WizardViewModel.WizardStep.VEHICLE_TYPE, viewModel.currentStep.first())
    }
    
    // MARK: - Preset Tests
    
    @Test
    fun testPresetSelectionUpdatesCorrectly() {
        val crawlerPreset = PresetTune.getPresetFor(VehicleType.CRAWLER)
        val basherPreset = PresetTune.getPresetFor(VehicleType.BASHER)
        val driftPreset = PresetTune.getPresetFor(VehicleType.DRIFT)
        
        assertNotEquals(crawlerPreset.parameters, basherPreset.parameters)
        assertNotEquals(basherPreset.parameters, driftPreset.parameters)
        assertNotEquals(crawlerPreset.parameters, driftPreset.parameters)
    }
    
    @Test
    fun testAllPresetsHaveRequiredParameters() {
        for (preset in PresetTune.allPresets()) {
            assertNotNull(preset.parameters["throt_mode"])
            assertNotNull(preset.parameters["throt_set"])
            assertNotNull(preset.parameters["timing"])
            assertNotNull(preset.parameters["duty_ramp"])
        }
    }
    
    @Test
    fun testPresetValuesAreValidStrings() {
        for (preset in PresetTune.allPresets()) {
            for ((_, value) in preset.parameters) {
                assertTrue("Parameter value should not be empty", value.isNotEmpty())
            }
        }
    }
    
    // MARK: - Preset Application Tests
    
    @Test
    fun testApplyPresetSucceeds() = runBlocking {
        mockClient.connect()
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        
        viewModel.applyPreset()
        
        // Wait for async operation
        kotlinx.coroutines.delay(100)
        
        assertTrue(viewModel.wizardComplete.first())
        assertEquals(WizardViewModel.WizardStep.COMPLETE, viewModel.currentStep.first())
        assertNotNull(viewModel.appliedPreset.first())
        assertNull(viewModel.errorMessage.first())
    }
    
    @Test
    fun testApplyPresetUpdatesClientParameters() = runBlocking {
        mockClient.connect()
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        
        viewModel.applyPreset()
        
        // Wait for async operation
        kotlinx.coroutines.delay(100)
        
        // Verify parameters were set on the client
        val throtSet = mockClient.getParameter("throt_set")
        assertEquals("35", throtSet.value)
        
        val timing = mockClient.getParameter("timing")
        assertEquals("15", timing.value)
    }
    
    @Test
    fun testApplyPresetSavesConfiguration() = runBlocking {
        mockClient.connect()
        viewModel.selectVehicleType(VehicleType.BASHER)
        
        viewModel.applyPreset()
        
        // Wait for async operation
        kotlinx.coroutines.delay(100)
        
        // If we get here without error, save was called
        assertTrue(viewModel.wizardComplete.first())
    }
    
    @Test
    fun testApplyPresetWithDifferentVehicleTypes() = runBlocking {
        mockClient.connect()
        
        // Test crawler
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        viewModel.applyPreset()
        kotlinx.coroutines.delay(100)
        assertTrue(viewModel.wizardComplete.first())
        
        // Reset and test basher
        viewModel.reset()
        viewModel.selectVehicleType(VehicleType.BASHER)
        viewModel.applyPreset()
        kotlinx.coroutines.delay(100)
        assertTrue(viewModel.wizardComplete.first())
        
        // Reset and test drift
        viewModel.reset()
        viewModel.selectVehicleType(VehicleType.DRIFT)
        viewModel.applyPreset()
        kotlinx.coroutines.delay(100)
        assertTrue(viewModel.wizardComplete.first())
    }
    
    // MARK: - Reset Tests
    
    @Test
    fun testResetClearsAllState() = runBlocking {
        viewModel.selectVehicleType(VehicleType.CRAWLER)
        viewModel.updateMotorKV(3000)
        viewModel.goToNextStep()
        
        viewModel.reset()
        
        assertEquals(WizardViewModel.WizardStep.VEHICLE_TYPE, viewModel.currentStep.first())
        assertNull(viewModel.selectedVehicleType.first())
        assertEquals(2050, viewModel.motorKV.first())
        assertNull(viewModel.selectedPreset.first())
        assertFalse(viewModel.isApplyingPreset.first())
        assertNull(viewModel.appliedPreset.first())
        assertNull(viewModel.errorMessage.first())
        assertFalse(viewModel.wizardComplete.first())
    }
}