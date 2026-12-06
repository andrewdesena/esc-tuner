package com.esctuner.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.esctuner.models.PresetTune
import com.esctuner.models.VehicleType
import com.esctuner.viewmodels.WizardViewModel

/**
 * Guided Setup Wizard UI
 */
@Composable
fun GuidedSetupWizardScreen(
    viewModel: WizardViewModel,
    onDismiss: () -> Unit
) {
    val currentStep by viewModel.currentStep.collectAsState()
    val selectedVehicleType by viewModel.selectedVehicleType.collectAsState()
    val motorKV by viewModel.motorKV.collectAsState()
    val selectedPreset by viewModel.selectedPreset.collectAsState()
    val isApplyingPreset by viewModel.isApplyingPreset.collectAsState()
    val appliedPreset by viewModel.appliedPreset.collectAsState()
    val errorMessage by viewModel.errorMessage.collectAsState()
    val wizardComplete by viewModel.wizardComplete.collectAsState()
    
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(16.dp)
    ) {
        // Progress indicator
        WizardProgressBar(currentStep = currentStep.ordinal, totalSteps = 5)
        
        Spacer(modifier = Modifier.height(24.dp))
        
        // Step content
        when (currentStep) {
            WizardViewModel.WizardStep.VEHICLE_TYPE -> {
                VehicleTypeStep(
                    selectedType = selectedVehicleType,
                    onSelectType = { viewModel.selectVehicleType(it) }
                )
            }
            WizardViewModel.WizardStep.MOTOR_SPEC -> {
                MotorSpecStep(
                    motorKV = motorKV,
                    selectedVehicleType = selectedVehicleType,
                    onUpdateKV = { viewModel.updateMotorKV(it) }
                )
            }
            WizardViewModel.WizardStep.PREVIEW -> {
                PreviewStep(
                    preset = selectedPreset,
                    motorKV = motorKV,
                    errorMessage = errorMessage
                )
            }
            WizardViewModel.WizardStep.APPLYING -> {
                ApplyingStep(errorMessage = errorMessage)
            }
            WizardViewModel.WizardStep.COMPLETE -> {
                CompleteStep(
                    appliedPreset = appliedPreset,
                    onDone = onDismiss
                )
            }
        }
        
        // Navigation buttons (hidden during applying and complete)
        if (currentStep != WizardViewModel.WizardStep.APPLYING && 
            currentStep != WizardViewModel.WizardStep.COMPLETE) {
            Spacer(modifier = Modifier.height(16.dp))
            
            WizardNavigationButtons(
                canProceed = viewModel.canProceed(),
                onBack = { viewModel.goToPreviousStep() },
                onNext = { 
                    if (currentStep == WizardViewModel.WizardStep.PREVIEW) {
                        viewModel.applyPreset()
                    } else {
                        viewModel.goToNextStep()
                    }
                },
                showBack = currentStep != WizardViewModel.WizardStep.VEHICLE_TYPE,
                nextButtonText = when (currentStep) {
                    WizardViewModel.WizardStep.VEHICLE_TYPE -> 
                        if (selectedVehicleType == null) "Select a vehicle type" else "Next"
                    WizardViewModel.WizardStep.PREVIEW -> "Apply Preset"
                    else -> "Next"
                }
            )
        }
    }
}

/**
 * Progress bar showing current step
 */
@Composable
fun WizardProgressBar(currentStep: Int, totalSteps: Int) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically
    ) {
        repeat(totalSteps) { step ->
            Box(
                modifier = Modifier
                    .size(10.dp)
                    .background(
                        color = if (step <= currentStep) 
                            MaterialTheme.colorScheme.primary 
                        else 
                            MaterialTheme.colorScheme.surfaceVariant,
                        shape = CircleShape
                    )
            )
            if (step < totalSteps - 1) {
                Spacer(modifier = Modifier.width(8.dp))
            }
        }
    }
}

/**
 * Step 1: Vehicle Type Selection
 */
@Composable
fun VehicleTypeStep(
    selectedType: VehicleType?,
    onSelectType: (VehicleType) -> Unit
) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(
            text = "Choose your vehicle type to get started with a preset tune.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(bottom = 24.dp)
        )
        
        VehicleType.allTypes().forEach { type ->
            VehicleTypeCard(
                type = type,
                isSelected = selectedType == type,
                onSelect = { onSelectType(type) }
            )
            Spacer(modifier = Modifier.height(12.dp))
        }
    }
}

/**
 * Vehicle type card
 */
@Composable
fun VehicleTypeCard(
    type: VehicleType,
    isSelected: Boolean,
    onSelect: () -> Unit
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onSelect() },
        colors = CardDefaults.cardColors(
            containerColor = if (isSelected) 
                MaterialTheme.colorScheme.primary 
            else 
                MaterialTheme.colorScheme.surfaceVariant
        )
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(
                imageVector = when (type) {
                    VehicleType.CRAWLER -> Icons.Default.Mountain
                    VehicleType.BASHER -> Icons.Default.Favorite
                    VehicleType.DRIFT -> Icons.Default.DirectionsCar
                },
                contentDescription = null,
                tint = if (isSelected) 
                    MaterialTheme.colorScheme.onPrimary 
                else 
                    MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(32.dp)
            )
            
            Spacer(modifier = Modifier.width(16.dp))
            
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = type.displayName,
                    style = MaterialTheme.typography.titleMedium,
                    color = if (isSelected) 
                        MaterialTheme.colorScheme.onPrimary 
                    else 
                        MaterialTheme.colorScheme.onSurface
                )
                Text(
                    text = type.description,
                    style = MaterialTheme.typography.bodySmall,
                    color = if (isSelected) 
                        MaterialTheme.colorScheme.onPrimary.copy(alpha = 0.8f) 
                    else 
                        MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            
            if (isSelected) {
                Icon(
                    imageVector = Icons.Default.CheckCircle,
                    contentDescription = "Selected",
                    tint = MaterialTheme.colorScheme.onPrimary
                )
            }
        }
    }
}

/**
 * Step 2: Motor KV Specification
 */
@Composable
fun MotorSpecStep(
    motorKV: Int,
    selectedVehicleType: VehicleType?,
    onUpdateKV: (Int) -> Unit
) {
    var kvInput by remember { mutableStateOf(motorKV.toString()) }
    
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(
            text = "Enter your motor's KV rating. This helps us optimize the preset for your motor.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(bottom = 24.dp)
        )
        
        Card(
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text(
                    text = "Motor KV",
                    style = MaterialTheme.typography.titleMedium
                )
                
                Spacer(modifier = Modifier.height(12.dp))
                
                OutlinedTextField(
                    value = kvInput,
                    onValueChange = { newValue ->
                        kvInput = newValue
                        newValue.toIntOrNull()?.let { kv ->
                            onUpdateKV(kv)
                        }
                    },
                    label = { Text("KV Rating") },
                    modifier = Modifier.width(150.dp)
                )
                
                Spacer(modifier = Modifier.height(8.dp))
                
                Text(
                    text = "Common values: 1750, 2050, 2400, 3000, 3600",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
        
        if (selectedVehicleType != null) {
            Spacer(modifier = Modifier.height(24.dp))
            
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    text = "Selected Vehicle:",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Text(
                    text = selectedVehicleType.displayName,
                    style = MaterialTheme.typography.titleLarge
                )
            }
        }
    }
}

/**
 * Step 3: Preview Preset
 */
@Composable
fun PreviewStep(
    preset: PresetTune?,
    motorKV: Int,
    errorMessage: String?
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        preset?.let { preset ->
            Card(
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp)
                ) {
                    Text(
                        text = preset.name,
                        style = MaterialTheme.typography.headlineSmall
                    )
                    
                    Spacer(modifier = Modifier.height(8.dp))
                    
                    Text(
                        text = preset.description,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    
                    Spacer(modifier = Modifier.height(16.dp))
                    
                    Divider()
                    
                    Spacer(modifier = Modifier.height(16.dp))
                    
                    Text(
                        text = "Parameters to be applied:",
                        style = MaterialTheme.typography.titleSmall
                    )
                    
                    Spacer(modifier = Modifier.height(8.dp))
                    
                    preset.parameters.keys.sorted().forEach { paramName ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 4.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(
                                text = paramName,
                                style = MaterialTheme.typography.bodyMedium.copy(
                                    fontFamily = FontFamily.Monospace
                                ),
                                color = MaterialTheme.colorScheme.primary
                            )
                            Text(
                                text = preset.parameters[paramName] ?: "",
                                style = MaterialTheme.typography.bodyMedium.copy(
                                    fontFamily = FontFamily.Monospace
                                ),
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                    
                    Spacer(modifier = Modifier.height(16.dp))
                    
                    Divider()
                    
                    Spacer(modifier = Modifier.height(16.dp))
                    
                    Text(
                        text = "Motor KV: $motorKV",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
        
        errorMessage?.let { error ->
            Spacer(modifier = Modifier.height(16.dp))
            
            Text(
                text = error,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.error,
                textAlign = TextAlign.Center
            )
        }
    }
}

/**
 * Step 4: Applying Preset
 */
@Composable
fun ApplyingStep(errorMessage: String?) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        CircularProgressIndicator(
            modifier = Modifier.size(48.dp)
        )
        
        Spacer(modifier = Modifier.height(24.dp))
        
        Text(
            text = "Applying preset to ESC...",
            style = MaterialTheme.typography.titleMedium
        )
        
        Spacer(modifier = Modifier.height(8.dp))
        
        Text(
            text = "This will update all parameters and save to ESC memory.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 32.dp)
        )
        
        errorMessage?.let { error ->
            Spacer(modifier = Modifier.height(16.dp))
            
            Text(
                text = error,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.error,
                textAlign = TextAlign.Center
            )
        }
    }
}

/**
 * Step 5: Complete
 */
@Composable
fun CompleteStep(
    appliedPreset: PresetTune?,
    onDone: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.CheckCircle,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
            modifier = Modifier.size(64.dp)
        )
        
        Spacer(modifier = Modifier.height(24.dp))
        
        Text(
            text = "Preset Applied Successfully!",
            style = MaterialTheme.typography.headlineSmall
        )
        
        appliedPreset?.let { preset ->
            Spacer(modifier = Modifier.height(8.dp))
            
            Text(
                text = "${preset.name} has been applied to your ESC.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center
            )
        }
        
        Spacer(modifier = Modifier.height(16.dp))
        
        Text(
            text = "You can now fine-tune individual parameters or drive and test your tune.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 32.dp)
        )
        
        Spacer(modifier = Modifier.height(32.dp))
        
        Button(onClick = onDone) {
            Text("Done")
        }
    }
}

/**
 * Navigation buttons
 */
@Composable
fun WizardNavigationButtons(
    canProceed: Boolean,
    onBack: () -> Unit,
    onNext: () -> Unit,
    showBack: Boolean,
    nextButtonText: String
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        if (showBack) {
            OutlinedButton(
                onClick = onBack,
                modifier = Modifier.weight(1f)
            ) {
                Text("Back")
            }
        }
        
        Button(
            onClick = onNext,
            enabled = canProceed,
            modifier = Modifier.weight(1f)
        ) {
            Text(nextButtonText)
        }
    }
}