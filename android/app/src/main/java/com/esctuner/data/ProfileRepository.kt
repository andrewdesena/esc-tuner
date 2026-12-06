package com.esctuner.data

import com.esctuner.network.Parameter
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Vehicle model representing a physical RC car/truck/buggy
 */
data class Vehicle(
    val id: String = java.util.UUID.randomUUID().toString(),
    val name: String,
    val vehicleType: VehicleType,
    val make: String = "",
    val model: String = "",
    val profiles: MutableList<Profile> = mutableListOf(),
    val createdAt: Long = System.currentTimeMillis()
) {
    enum class VehicleType {
        CRAWLER,
        BASHER,
        DRIFT,
        RACER,
        OTHER
    }
    
    val displayName: String
        get() = if (make.isEmpty() && model.isEmpty()) {
            name
        } else {
            "$name ($make $model)".trim()
        }
}

/**
 * Profile repository interface for managing vehicles and profiles
 */
interface ProfileRepository {
    // Vehicle operations
    suspend fun getAllVehicles(): List<Vehicle>
    suspend fun getVehicle(id: String): Vehicle?
    suspend fun createVehicle(vehicle: Vehicle)
    suspend fun updateVehicle(vehicle: Vehicle)
    suspend fun deleteVehicle(id: String)
    
    // Profile operations
    suspend fun getProfiles(vehicleId: String): List<Profile>
    suspend fun getProfile(id: String): Profile?
    suspend fun createProfile(profile: Profile, vehicleId: String)
    suspend fun updateProfile(profile: Profile)
    suspend fun deleteProfile(id: String)
    
    // Profile switching
    suspend fun switchProfile(profileId: String, vehicleId: String)
    suspend fun getActiveProfile(vehicleId: String): Profile?
}

/**
 * In-memory implementation of ProfileRepository
 */
class InMemoryProfileRepository : ProfileRepository {
    private val vehicles = mutableListOf<Vehicle>()
    private val activeProfiles = mutableMapOf<String, String>() // vehicleId -> profileId
    
    // Vehicle operations
    override suspend fun getAllVehicles(): List<Vehicle> {
        return vehicles.toList()
    }
    
    override suspend fun getVehicle(id: String): Vehicle? {
        return vehicles.find { it.id == id }
    }
    
    override suspend fun createVehicle(vehicle: Vehicle) {
        vehicles.add(vehicle)
    }
    
    override suspend fun updateVehicle(vehicle: Vehicle) {
        val index = vehicles.indexOfFirst { it.id == vehicle.id }
        if (index != -1) {
            vehicles[index] = vehicle
        } else {
            throw Exception("Vehicle not found")
        }
    }
    
    override suspend fun deleteVehicle(id: String) {
        vehicles.removeAll { it.id == id }
        activeProfiles.remove(id)
    }
    
    // Profile operations
    override suspend fun getProfiles(vehicleId: String): List<Profile> {
        val vehicle = vehicles.find { it.id == vehicleId }
            ?: throw Exception("Vehicle not found")
        return vehicle.profiles.toList()
    }
    
    override suspend fun getProfile(id: String): Profile? {
        for (vehicle in vehicles) {
            val profile = vehicle.profiles.find { it.id == id }
            if (profile != null) {
                return profile
            }
        }
        return null
    }
    
    override suspend fun createProfile(profile: Profile, vehicleId: String) {
        val vehicle = vehicles.find { it.id == vehicleId }
            ?: throw Exception("Vehicle not found")
        
        val profileWithVehicle = profile.copy(vehicleId = vehicleId)
        vehicle.profiles.add(profileWithVehicle)
    }
    
    override suspend fun updateProfile(profile: Profile) {
        val vehicleId = profile.vehicleId
            ?: throw Exception("Profile has no vehicle ID")
        
        val vehicle = vehicles.find { it.id == vehicleId }
            ?: throw Exception("Vehicle not found")
        
        val profileIndex = vehicle.profiles.indexOfFirst { it.id == profile.id }
        if (profileIndex != -1) {
            vehicle.profiles[profileIndex] = profile
        } else {
            throw Exception("Profile not found")
        }
    }
    
    override suspend fun deleteProfile(id: String) {
        for (vehicle in vehicles) {
            val profileIndex = vehicle.profiles.indexOfFirst { it.id == id }
            if (profileIndex != -1) {
                vehicle.profiles.removeAt(profileIndex)
                if (activeProfiles[vehicle.id] == id) {
                    activeProfiles.remove(vehicle.id)
                }
                return
            }
        }
        throw Exception("Profile not found")
    }
    
    // Profile switching
    override suspend fun switchProfile(profileId: String, vehicleId: String) {
        if (vehicles.none { it.id == vehicleId }) {
            throw Exception("Vehicle not found")
        }
        
        val profile = getProfile(profileId)
            ?: throw Exception("Profile not found")
        
        if (profile.vehicleId != vehicleId) {
            throw Exception("Profile does not belong to this vehicle")
        }
        
        activeProfiles[vehicleId] = profileId
    }
    
    override suspend fun getActiveProfile(vehicleId: String): Profile? {
        val profileId = activeProfiles[vehicleId] ?: return null
        return getProfile(profileId)
    }
}

/**
 * Profile management state holder
 */
class ProfileManagementState(
    private val repository: ProfileRepository
) {
    private val _vehicles = MutableStateFlow<List<Vehicle>>(emptyList())
    val vehicles: StateFlow<List<Vehicle>> = _vehicles.asStateFlow()
    
    private val _selectedVehicle = MutableStateFlow<Vehicle?>(null)
    val selectedVehicle: StateFlow<Vehicle?> = _selectedVehicle.asStateFlow()
    
    private val _profiles = MutableStateFlow<List<Profile>>(emptyList())
    val profiles: StateFlow<List<Profile>> = _profiles.asStateFlow()
    
    private val _activeProfile = MutableStateFlow<Profile?>(null)
    val activeProfile: StateFlow<Profile?> = _activeProfile.asStateFlow()
    
    private val _isLoading = MutableStateFlow(false)
    val isLoading: StateFlow<Boolean> = _isLoading.asStateFlow()
    
    private val _error = MutableStateFlow<String?>(null)
    val error: StateFlow<String?> = _error.asStateFlow()
    
    // Vehicle operations
    suspend fun loadVehicles() {
        _isLoading.value = true
        _error.value = null
        
        try {
            _vehicles.value = repository.getAllVehicles()
        } catch (e: Exception) {
            _error.value = "Failed to load vehicles: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun createVehicle(name: String, type: Vehicle.VehicleType, make: String = "", model: String = "") {
        _isLoading.value = true
        _error.value = null
        
        try {
            val vehicle = Vehicle(name = name, vehicleType = type, make = make, model = model)
            repository.createVehicle(vehicle)
            loadVehicles()
        } catch (e: Exception) {
            _error.value = "Failed to create vehicle: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun deleteVehicle(vehicle: Vehicle) {
        _isLoading.value = true
        _error.value = null
        
        try {
            repository.deleteVehicle(vehicle.id)
            if (_selectedVehicle.value?.id == vehicle.id) {
                _selectedVehicle.value = null
                _profiles.value = emptyList()
                _activeProfile.value = null
            }
            loadVehicles()
        } catch (e: Exception) {
            _error.value = "Failed to delete vehicle: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun selectVehicle(vehicle: Vehicle) {
        _selectedVehicle.value = vehicle
        _isLoading.value = true
        _error.value = null
        
        try {
            _profiles.value = repository.getProfiles(vehicle.id)
            _activeProfile.value = repository.getActiveProfile(vehicle.id)
        } catch (e: Exception) {
            _error.value = "Failed to load profiles: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    fun clearSelection() {
        _selectedVehicle.value = null
        _profiles.value = emptyList()
        _activeProfile.value = null
    }
    
    // Profile operations
    suspend fun createProfile(name: String, description: String, motorSpec: Profile.MotorSpec, parameters: Map<String, String> = emptyMap()) {
        val vehicle = _selectedVehicle.value ?: return
        
        _isLoading.value = true
        _error.value = null
        
        try {
            val profile = Profile(
                name = name,
                description = description,
                motorSpec = motorSpec,
                parameters = parameters.toMutableMap()
            )
            repository.createProfile(profile, vehicle.id)
            selectVehicle(vehicle)
        } catch (e: Exception) {
            _error.value = "Failed to create profile: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun updateProfile(profile: Profile) {
        val vehicle = _selectedVehicle.value ?: return
        
        _isLoading.value = true
        _error.value = null
        
        try {
            val updatedProfile = profile.copy(updatedAt = System.currentTimeMillis())
            repository.updateProfile(updatedProfile)
            selectVehicle(vehicle)
        } catch (e: Exception) {
            _error.value = "Failed to update profile: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun deleteProfile(profile: Profile) {
        val vehicle = _selectedVehicle.value ?: return
        
        _isLoading.value = true
        _error.value = null
        
        try {
            repository.deleteProfile(profile.id)
            if (_activeProfile.value?.id == profile.id) {
                _activeProfile.value = null
            }
            selectVehicle(vehicle)
        } catch (e: Exception) {
            _error.value = "Failed to delete profile: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    suspend fun switchProfile(profile: Profile, client: com.esctuner.network.WiFiLinkerClient) {
        val vehicle = _selectedVehicle.value ?: return
        
        _isLoading.value = true
        _error.value = null
        
        try {
            // Update repository
            repository.switchProfile(profile.id, vehicle.id)
            _activeProfile.value = profile
            
            // Apply profile parameters to ESC via WebSocket
            if (client.connectionState.value is com.esctuner.network.ConnectionState.Connected) {
                for ((paramName, paramValue) in profile.parameters) {
                    client.setParameter(paramName, paramValue)
                }
                
                // Save configuration to ESC
                client.saveConfiguration()
            }
        } catch (e: Exception) {
            _error.value = "Failed to switch profile: ${e.message}"
        }
        
        _isLoading.value = false
    }
    
    // Parameter capture
    suspend fun captureCurrentParameters(client: com.esctuner.network.WiFiLinkerClient): Map<String, String> {
        val parameters = mutableMapOf<String, String>()
        
        try {
            val allParams = client.getAllParameters()
            for (param in allParams) {
                parameters[param.name] = param.value
            }
        } catch (e: Exception) {
            println("Failed to capture parameters: ${e.message}")
        }
        
        return parameters
    }
}