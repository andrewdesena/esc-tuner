package com.esctuner.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.esctuner.data.*
import com.esctuner.network.MockWiFiLinkerClient
import com.esctuner.network.WiFiLinkerClient
import kotlinx.coroutines.launch

/**
 * Profile Management Screen
 */
@Composable
fun ProfileManagementScreen(
    profileState: ProfileManagementViewModel
) {
    val vehicles by profileState.vehicles.collectAsState()
    val selectedVehicle by profileState.selectedVehicle.collectAsState()
    val profiles by profileState.profiles.collectAsState()
    val activeProfile by profileState.activeProfile.collectAsState()
    val isLoading by profileState.isLoading.collectAsState()
    val error by profileState.error.collectAsState()
    
    var showCreateVehicleDialog by remember { mutableStateOf(false) }
    var showCreateProfileDialog by remember { mutableStateOf(false) }
    
    LaunchedEffect(Unit) {
        profileState.loadVehicles()
    }
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { 
                    Text(selectedVehicle?.name ?: "My Garage")
                },
                navigationIcon = {
                    if (selectedVehicle != null) {
                        IconButton(onClick = { profileState.clearSelection() }) {
                            Icon(Icons.Default.ArrowBack, contentDescription = "Back")
                        }
                    }
                },
                actions = {
                    if (selectedVehicle == null) {
                        IconButton(onClick = { showCreateVehicleDialog = true }) {
                            Icon(Icons.Default.Add, contentDescription = "Create Vehicle")
                        }
                    }
                }
            )
        }
    ) { paddingValues ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues)
        ) {
            when {
                isLoading -> {
                    CircularProgressIndicator(
                        modifier = Modifier.align(Alignment.Center)
                    )
                }
                error != null -> {
                    ErrorView(
                        message = error!!,
                        onRetry = { profileState.loadVehicles() }
                    )
                }
                selectedVehicle == null -> {
                    VehicleList(
                        vehicles = vehicles,
                        onSelectVehicle = { vehicle ->
                            viewModelScope.launch {
                                profileState.selectVehicle(vehicle)
                            }
                        },
                        onCreateVehicle = { showCreateVehicleDialog = true }
                    )
                }
                else -> {
                    ProfileList(
                        vehicle = selectedVehicle!!,
                        profiles = profiles,
                        activeProfile = activeProfile,
                        onSelectProfile = { profile ->
                            viewModelScope.launch {
                                profileState.switchProfile(profile)
                            }
                        },
                        onCreateProfile = { showCreateProfileDialog = true },
                        onDeleteProfile = { profile ->
                            viewModelScope.launch {
                                profileState.deleteProfile(profile)
                            }
                        }
                    )
                }
            }
        }
    }
    
    if (showCreateVehicleDialog) {
        CreateVehicleDialog(
            onCreate = { name, type, make, model ->
                viewModelScope.launch {
                    profileState.createVehicle(name, type, make, model)
                    showCreateVehicleDialog = false
                }
            },
            onDismiss = { showCreateVehicleDialog = false }
        )
    }
    
    if (showCreateProfileDialog) {
        CreateProfileDialog(
            onCreate = { name, description, kv, poles ->
                viewModelScope.launch {
                    val params = profileState.captureCurrentParameters()
                    profileState.createProfile(
                        name = name,
                        description = description,
                        motorSpec = Profile.MotorSpec(kv = kv, poleCount = poles),
                        parameters = params
                    )
                    showCreateProfileDialog = false
                }
            },
            onDismiss = { showCreateProfileDialog = false }
        )
    }
}

/**
 * Vehicle List Composable
 */
@Composable
fun VehicleList(
    vehicles: List<Vehicle>,
    onSelectVehicle: (Vehicle) -> Unit,
    onCreateVehicle: () -> Unit
) {
    if (vehicles.isEmpty()) {
        Column(
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Icon(
                imageVector = Icons.Default.DirectionsCar,
                contentDescription = null,
                modifier = Modifier.size(64.dp),
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
            
            Spacer(modifier = Modifier.height(16.dp))
            
            Text(
                text = "No Vehicles",
                style = MaterialTheme.typography.headlineMedium
            )
            
            Spacer(modifier = Modifier.height(8.dp))
            
            Text(
                text = "Create your first vehicle to start managing profiles",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = 32.dp)
            )
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Button(onClick = onCreateVehicle) {
                Text("Create Vehicle")
            }
        }
    } else {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            items(vehicles) { vehicle ->
                VehicleCard(
                    vehicle = vehicle,
                    onClick = { onSelectVehicle(vehicle) }
                )
            }
        }
    }
}

/**
 * Vehicle Card Composable
 */
@Composable
fun VehicleCard(
    vehicle: Vehicle,
    onClick: () -> Unit
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text(
                    text = vehicle.name,
                    style = MaterialTheme.typography.titleMedium
                )
                
                Text(
                    text = vehicle.vehicleType.name.lowercase().replaceFirstChar { it.uppercase() },
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                
                if (vehicle.make.isNotEmpty() || vehicle.model.isNotEmpty()) {
                    Text(
                        text = "${vehicle.make} ${vehicle.model}".trim(),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
            
            Icon(
                imageVector = Icons.Default.ChevronRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

/**
 * Profile List Composable
 */
@Composable
fun ProfileList(
    vehicle: Vehicle,
    profiles: List<Profile>,
    activeProfile: Profile?,
    onSelectProfile: (Profile) -> Unit,
    onCreateProfile: () -> Unit,
    onDeleteProfile: (Profile) -> Unit
) {
    if (profiles.isEmpty()) {
        Column(
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Icon(
                imageVector = Icons.Default.Tune,
                contentDescription = null,
                modifier = Modifier.size(64.dp),
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
            
            Spacer(modifier = Modifier.height(16.dp))
            
            Text(
                text = "No Profiles",
                style = MaterialTheme.typography.headlineMedium
            )
            
            Spacer(modifier = Modifier.height(8.dp))
            
            Text(
                text = "Create a profile to save your current tune",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = 32.dp)
            )
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Button(onClick = onCreateProfile) {
                Text("Create Profile")
            }
        }
    } else {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            item {
                Text(
                    text = "Profiles",
                    style = MaterialTheme.typography.headlineSmall
                )
            }
            
            items(profiles) { profile ->
                ProfileCard(
                    profile = profile,
                    isActive = profile.id == activeProfile?.id,
                    onSelect = { onSelectProfile(profile) },
                    onDelete = { onDeleteProfile(profile) }
                )
            }
        }
    }
}

/**
 * Profile Card Composable
 */
@Composable
fun ProfileCard(
    profile: Profile,
    isActive: Boolean,
    onSelect: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = profile.name,
                        style = MaterialTheme.typography.titleMedium
                    )
                    
                    if (isActive) {
                        Spacer(modifier = Modifier.width(8.dp))
                        Icon(
                            imageVector = Icons.Default.CheckCircle,
                            contentDescription = "Active",
                            tint = MaterialTheme.colorScheme.primary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                }
                
                if (profile.description.isNotEmpty()) {
                    Text(
                        text = profile.description,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                
                Text(
                    text = "KV: ${profile.motorSpec.kv}, Poles: ${profile.motorSpec.poleCount}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            
            Row {
                IconButton(onClick = onSelect) {
                    Icon(
                        imageVector = Icons.Default.ArrowForward,
                        contentDescription = "Switch to profile"
                    )
                }
                
                IconButton(onClick = onDelete) {
                    Icon(
                        imageVector = Icons.Default.Delete,
                        contentDescription = "Delete profile",
                        tint = MaterialTheme.colorScheme.error
                    )
                }
            }
        }
    }
}

/**
 * Create Vehicle Dialog
 */
@Composable
fun CreateVehicleDialog(
    onCreate: (String, Vehicle.VehicleType, String, String) -> Unit,
    onDismiss: () -> Unit
) {
    var name by remember { mutableStateOf("") }
    var type by remember { mutableStateOf(Vehicle.VehicleType.CRAWLER) }
    var make by remember { mutableStateOf("") }
    var model by remember { mutableStateOf("") }
    var expanded by remember { mutableStateOf(false) }
    
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("New Vehicle") },
        text = {
            Column {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Name") },
                    modifier = Modifier.fillMaxWidth()
                )
                
                Spacer(modifier = Modifier.height(8.dp))
                
                ExposedDropdownMenuBox(
                    expanded = expanded,
                    onExpandedChange = { expanded = !expanded }
                ) {
                    OutlinedTextField(
                        value = type.name.lowercase().replaceFirstChar { it.uppercase() },
                        onValueChange = {},
                        readOnly = true,
                        label = { Text("Type") },
                        trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded = expanded) },
                        modifier = Modifier
                            .fillMaxWidth()
                            .menuAnchor()
                    )
                    
                    ExposedDropdownMenu(
                        expanded = expanded,
                        onDismissRequest = { expanded = false }
                    ) {
                        Vehicle.VehicleType.entries.forEach { vehicleType ->
                            DropdownMenuItem(
                                text = { Text(vehicleType.name.lowercase().replaceFirstChar { it.uppercase() }) },
                                onClick = {
                                    type = vehicleType
                                    expanded = false
                                }
                            )
                        }
                    }
                }
                
                Spacer(modifier = Modifier.height(8.dp))
                
                OutlinedTextField(
                    value = make,
                    onValueChange = { make = it },
                    label = { Text("Make (optional)") },
                    modifier = Modifier.fillMaxWidth()
                )
                
                Spacer(modifier = Modifier.height(8.dp))
                
                OutlinedTextField(
                    value = model,
                    onValueChange = { model = it },
                    label = { Text("Model (optional)") },
                    modifier = Modifier.fillMaxWidth()
                )
            }
        },
        confirmButton = {
            Button(
                onClick = { onCreate(name, type, make, model) },
                enabled = name.isNotBlank()
            ) {
                Text("Create")
            }
        },
        dismissButton = {
            OutlinedButton(onClick = onDismiss) {
                Text("Cancel")
            }
        }
    )
}

/**
 * Create Profile Dialog
 */
@Composable
fun CreateProfileDialog(
    onCreate: (String, String, Int, Int) -> Unit,
    onDismiss: () -> Unit
) {
    var name by remember { mutableStateOf("") }
    var description by remember { mutableStateOf("") }
    var kv by remember { mutableStateOf(2050) }
    var poleCount by remember { mutableStateOf(14) }
    
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("New Profile") },
        text = {
            Column {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Name") },
                    modifier = Modifier.fillMaxWidth()
                )
                
                Spacer(modifier = Modifier.height(8.dp))
                
                OutlinedTextField(
                    value = description,
                    onValueChange = { description = it },
                    label = { Text("Description (optional)") },
                    modifier = Modifier.fillMaxWidth()
                )
                
                Spacer(modifier = Modifier.height(16.dp))
                
                Text("Motor Specification", style = MaterialTheme.typography.titleSmall)
                
                Spacer(modifier = Modifier.height(8.dp))
                
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("KV: $kv")
                    Row {
                        IconButton(onClick = { kv = (kv - 100).coerceAtLeast(100) }) {
                            Icon(Icons.Default.Remove, contentDescription = "Decrease KV")
                        }
                        IconButton(onClick = { kv = (kv + 100).coerceAtMost(10000) }) {
                            Icon(Icons.Default.Add, contentDescription = "Increase KV")
                        }
                    }
                }
                
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Pole Count: $poleCount")
                    Row {
                        IconButton(onClick = { poleCount = (poleCount - 2).coerceAtLeast(2) }) {
                            Icon(Icons.Default.Remove, contentDescription = "Decrease poles")
                        }
                        IconButton(onClick = { poleCount = (poleCount + 2).coerceAtMost(30) }) {
                            Icon(Icons.Default.Add, contentDescription = "Increase poles")
                        }
                    }
                }
            }
        },
        confirmButton = {
            Button(
                onClick = { onCreate(name, description, kv, poleCount) },
                enabled = name.isNotBlank()
            ) {
                Text("Create")
            }
        },
        dismissButton = {
            OutlinedButton(onClick = onDismiss) {
                Text("Cancel")
            }
        }
    )
}

/**
 * Profile Management ViewModel
 */
class ProfileManagementViewModel(
    private val repository: ProfileRepository = InMemoryProfileRepository(),
    private val client: WiFiLinkerClient = MockWiFiLinkerClient()
) : ViewModel() {
    
    private val state = ProfileManagementState(repository)
    
    val vehicles = state.vehicles
    val selectedVehicle = state.selectedVehicle
    val profiles = state.profiles
    val activeProfile = state.activeProfile
    val isLoading = state.isLoading
    val error = state.error
    
    fun loadVehicles() {
        viewModelScope.launch {
            state.loadVehicles()
        }
    }
    
    fun createVehicle(name: String, type: Vehicle.VehicleType, make: String = "", model: String = "") {
        viewModelScope.launch {
            state.createVehicle(name, type, make, model)
        }
    }
    
    fun deleteVehicle(vehicle: Vehicle) {
        viewModelScope.launch {
            state.deleteVehicle(vehicle)
        }
    }
    
    fun selectVehicle(vehicle: Vehicle) {
        viewModelScope.launch {
            state.selectVehicle(vehicle)
        }
    }
    
    fun clearSelection() {
        viewModelScope.launch {
            state.clearSelection()
        }
    }
    
    fun createProfile(name: String, description: String, motorSpec: Profile.MotorSpec, parameters: Map<String, String> = emptyMap()) {
        viewModelScope.launch {
            state.createProfile(name, description, motorSpec, parameters)
        }
    }
    
    fun updateProfile(profile: Profile) {
        viewModelScope.launch {
            state.updateProfile(profile)
        }
    }
    
    fun deleteProfile(profile: Profile) {
        viewModelScope.launch {
            state.deleteProfile(profile)
        }
    }
    
    fun switchProfile(profile: Profile) {
        viewModelScope.launch {
            state.switchProfile(profile, client)
        }
    }
    
    suspend fun captureCurrentParameters(): Map<String, String> {
        return state.captureCurrentParameters(client)
    }
}