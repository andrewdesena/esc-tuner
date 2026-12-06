package com.esctuner.viewmodels

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.esctuner.models.PresetTune
import com.esctuner.models.VehicleType
import com.esctuner.network.WiFiLinkerClient
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

/**
 * ViewModel for the Guided Setup Wizard
 */
class WizardViewModel(
    private val client: WiFiLinkerClient
) : ViewModel() {
    
    // MARK: - State
    
    private val _currentStep = MutableStateFlow(WizardStep.VEHICLE_TYPE)
    val currentStep: StateFlow<WizardStep> = _currentStep.asStateFlow()
    
    private val _selectedVehicleType = MutableStateFlow<VehicleType?>(null)
    val selectedVehicleType: StateFlow<VehicleType?> = _selectedVehicleType.asStateFlow()
    
    private val _motorKV = MutableStateFlow(2050)
    val motorKV: StateFlow<Int> = _motorKV.asStateFlow()
    
    private val _selectedPreset = MutableStateFlow<PresetTune?>(null)
    val selectedPreset: StateFlow<PresetTune?> = _selectedPreset.asStateFlow()
    
    private val _isApplyingPreset = MutableStateFlow(false)
    val isApplyingPreset: StateFlow<Boolean> = _isApplyingPreset.asStateFlow()
    
    private val _appliedPreset = MutableStateFlow<PresetTune?>(null)
    val appliedPreset: StateFlow<PresetTune?> = _appliedPreset.asStateFlow()
    
    private val _errorMessage = MutableStateFlow<String?>(null)
    val errorMessage: StateFlow<String?> = _errorMessage.asStateFlow()
    
    private val _wizardComplete = MutableStateFlow(false)
    val wizardComplete: StateFlow<Boolean> = _wizardComplete.asStateFlow()
    
    // MARK: - Wizard Steps
    
    enum class WizardStep(val title: String) {
        VEHICLE_TYPE("Vehicle Type"),
        MOTOR_SPEC("Motor Specification"),
        PREVIEW("Preview Preset"),
        APPLYING("Applying Preset"),
        COMPLETE("Complete")
    }
    
    // MARK: - Navigation
    
    fun selectVehicleType(type: VehicleType) {
        _selectedVehicleType.value = type
        _selectedPreset.value = PresetTune.getPresetFor(type)
        _errorMessage.value = null
    }
    
    fun updateMotorKV(kv: Int) {
        _motorKV.value = kv.coerceIn(1000, 5000)
    }
    
    fun goToNextStep() {
        val steps = WizardStep.values()
        val currentIndex = _currentStep.value.ordinal
        if (currentIndex < steps.size - 1) {
            _currentStep.value = steps[currentIndex + 1]
        }
    }
    
    fun goToPreviousStep() {
        val steps = WizardStep.values()
        val currentIndex = _currentStep.value.ordinal
        if (currentIndex > 0) {
            _currentStep.value = steps[currentIndex - 1]
        }
    }
    
    fun canProceed(): Boolean {
        return when (_currentStep.value) {
            WizardStep.VEHICLE_TYPE -> _selectedVehicleType.value != null
            WizardStep.MOTOR_SPEC -> {
                val kv = _motorKV.value
                kv in 1000..5000
            }
            WizardStep.PREVIEW -> _selectedPreset.value != null
            WizardStep.APPLYING, WizardStep.COMPLETE -> false
        }
    }
    
    // MARK: - Preset Application
    
    fun applyPreset() {
        val preset = _selectedPreset.value ?: run {
            _errorMessage.value = "No preset selected"
            return
        }
        
        _currentStep.value = WizardStep.APPLYING
        _isApplyingPreset.value = true
        _errorMessage.value = null
        
        viewModelScope.launch {
            try {
                // Apply each parameter from the preset
                preset.parameters.forEach { (paramName, value) ->
                    client.setParameter(paramName, value)
                }
                
                // Save configuration to ESC flash
                client.saveConfiguration()
                
                _appliedPreset.value = preset
                _wizardComplete.value = true
                _currentStep.value = WizardStep.COMPLETE
            } catch (e: Exception) {
                _errorMessage.value = "Failed to apply preset: ${e.message}"
                _currentStep.value = WizardStep.PREVIEW
            } finally {
                _isApplyingPreset.value = false
            }
        }
    }
    
    fun reset() {
        _currentStep.value = WizardStep.VEHICLE_TYPE
        _selectedVehicleType.value = null
        _motorKV.value = 2050
        _selectedPreset.value = null
        _isApplyingPreset.value = false
        _appliedPreset.value = null
        _errorMessage.value = null
        _wizardComplete.value = false
    }
}