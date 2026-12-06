package com.esctuner.storage

import android.content.Context
import android.content.SharedPreferences
import com.esctuner.models.*
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*

// MARK: - Local Storage Interface

/**
 * Abstract interface for local storage (offline-first)
 */
interface LocalStorage {
    suspend fun saveProfile(profile: Profile)
    suspend fun loadProfile(id: String): Profile?
    suspend fun loadAllProfiles(): List<Profile>
    suspend fun deleteProfile(id: String)
    
    suspend fun saveVehicle(vehicle: Vehicle)
    suspend fun loadVehicle(id: String): Vehicle?
    suspend fun loadAllVehicles(): List<Vehicle>
    suspend fun deleteVehicle(id: String)
    
    suspend fun saveParameterCatalog(catalog: List<Parameter>)
    suspend fun loadParameterCatalog(): List<Parameter>
}

// MARK: - SharedPreferences Implementation

/**
 * SharedPreferences-based local storage for offline-first operation
 */
class SharedPreferencesLocalStorage(context: Context) : LocalStorage {
    private val prefs: SharedPreferences = context.getSharedPreferences("esctuner_storage", Context.MODE_PRIVATE)
    private val dateFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
        timeZone = TimeZone.getTimeZone("UTC")
    }
    
    private val profilesKey = "profiles"
    private val vehiclesKey = "vehicles"
    private val parameterCatalogKey = "parameter_catalog"
    
    // MARK: - Profile Operations
    
    override suspend fun saveProfile(profile: Profile) {
        val profiles = loadAllProfiles().toMutableList()
        
        // Update or insert
        val index = profiles.indexOfFirst { it.id == profile.id }
        if (index >= 0) {
            profiles[index] = profile
        } else {
            profiles.add(profile)
        }
        
        val jsonArray = JSONArray()
        profiles.forEach { profile ->
            jsonArray.put(profileToJson(profile))
        }
        
        prefs.edit().putString(profilesKey, jsonArray.toString()).apply()
    }
    
    override suspend fun loadProfile(id: String): Profile? {
        val profiles = loadAllProfiles()
        return profiles.find { it.id == id }
    }
    
    override suspend fun loadAllProfiles(): List<Profile> {
        val jsonString = prefs.getString(profilesKey, null) ?: return emptyList()
        
        return try {
            val jsonArray = JSONArray(jsonString)
            (0 until jsonArray.length()).map { i ->
                jsonToProfile(jsonArray.getJSONObject(i))
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    override suspend fun deleteProfile(id: String) {
        val profiles = loadAllProfiles().toMutableList()
        profiles.removeAll { it.id == id }
        
        val jsonArray = JSONArray()
        profiles.forEach { profile ->
            jsonArray.put(profileToJson(profile))
        }
        
        prefs.edit().putString(profilesKey, jsonArray.toString()).apply()
    }
    
    // MARK: - Vehicle Operations
    
    override suspend fun saveVehicle(vehicle: Vehicle) {
        val vehicles = loadAllVehicles().toMutableList()
        
        // Update or insert
        val index = vehicles.indexOfFirst { it.id == vehicle.id }
        if (index >= 0) {
            vehicles[index] = vehicle
        } else {
            vehicles.add(vehicle)
        }
        
        val jsonArray = JSONArray()
        vehicles.forEach { vehicle ->
            jsonArray.put(vehicleToJson(vehicle))
        }
        
        prefs.edit().putString(vehiclesKey, jsonArray.toString()).apply()
    }
    
    override suspend fun loadVehicle(id: String): Vehicle? {
        val vehicles = loadAllVehicles()
        return vehicles.find { it.id == id }
    }
    
    override suspend fun loadAllVehicles(): List<Vehicle> {
        val jsonString = prefs.getString(vehiclesKey, null) ?: return emptyList()
        
        return try {
            val jsonArray = JSONArray(jsonString)
            (0 until jsonArray.length()).map { i ->
                jsonToVehicle(jsonArray.getJSONObject(i))
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    override suspend fun deleteVehicle(id: String) {
        val vehicles = loadAllVehicles().toMutableList()
        vehicles.removeAll { it.id == id }
        
        val jsonArray = JSONArray()
        vehicles.forEach { vehicle ->
            jsonArray.put(vehicleToJson(vehicle))
        }
        
        prefs.edit().putString(vehiclesKey, jsonArray.toString()).apply()
    }
    
    // MARK: - Parameter Catalog Operations
    
    override suspend fun saveParameterCatalog(catalog: List<Parameter>) {
        val jsonArray = JSONArray()
        catalog.forEach { param ->
            jsonArray.put(parameterToJson(param))
        }
        
        prefs.edit().putString(parameterCatalogKey, jsonArray.toString()).apply()
    }
    
    override suspend fun loadParameterCatalog(): List<Parameter> {
        val jsonString = prefs.getString(parameterCatalogKey, null) ?: return emptyList()
        
        return try {
            val jsonArray = JSONArray(jsonString)
            (0 until jsonArray.length()).map { i ->
                jsonToParameter(jsonArray.getJSONObject(i))
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    // MARK: - JSON Serialization Helpers
    
    private fun profileToJson(profile: Profile): JSONObject {
        return JSONObject().apply {
            put("id", profile.id)
            put("name", profile.name)
            put("description", profile.description)
            put("motorSpec", JSONObject().apply {
                put("kv", profile.motorSpec.kv)
                put("poleCount", profile.motorSpec.poleCount)
            })
            put("vehicleId", profile.vehicleId ?: JSONObject.NULL)
            put("parameters", JSONObject(profile.parameters))
            profile.telemetrySession?.let { session ->
                put("telemetrySession", JSONObject().apply {
                    put("id", session.id)
                    put("timestamp", session.timestamp)
                    put("duration", session.duration)
                    put("rpmSamples", JSONArray(session.rpmSamples))
                    put("currentSamples", JSONArray(session.currentSamples))
                    put("voltageSamples", JSONArray(session.voltageSamples))
                    put("temperatureSamples", JSONArray(session.temperatureSamples))
                })
            }
            put("createdAt", profile.createdAt)
            put("updatedAt", profile.updatedAt)
        }
    }
    
    private fun jsonToProfile(json: JSONObject): Profile {
        val motorSpecJson = json.getJSONObject("motorSpec")
        val motorSpec = Profile.MotorSpec(
            kv = motorSpecJson.getInt("kv"),
            poleCount = motorSpecJson.getInt("poleCount")
        )
        
        val paramsJson = json.getJSONObject("parameters")
        val parameters = mutableMapOf<String, String>()
        paramsJson.keys().forEach { key ->
            parameters[key] = paramsJson.getString(key)
        }
        
        val telemetrySession = if (json.has("telemetrySession") && !json.isNull("telemetrySession")) {
            val sessionJson = json.getJSONObject("telemetrySession")
            TelemetrySession(
                id = sessionJson.getString("id"),
                timestamp = sessionJson.getLong("timestamp"),
                duration = sessionJson.getDouble("duration"),
                rpmSamples = jsonDoubleList(sessionJson.getJSONArray("rpmSamples")),
                currentSamples = jsonDoubleList(sessionJson.getJSONArray("currentSamples")),
                voltageSamples = jsonDoubleList(sessionJson.getJSONArray("voltageSamples")),
                temperatureSamples = jsonDoubleList(sessionJson.getJSONArray("temperatureSamples"))
            )
        } else {
            null
        }
        
        return Profile(
            id = json.getString("id"),
            name = json.getString("name"),
            description = json.getString("description"),
            motorSpec = motorSpec,
            vehicleId = if (json.isNull("vehicleId")) null else json.getString("vehicleId"),
            parameters = parameters,
            telemetrySession = telemetrySession,
            createdAt = json.getLong("createdAt"),
            updatedAt = json.getLong("updatedAt")
        )
    }
    
    private fun vehicleToJson(vehicle: Vehicle): JSONObject {
        return JSONObject().apply {
            put("id", vehicle.id)
            put("name", vehicle.name)
            put("vehicleType", vehicle.vehicleType.name)
            put("make", vehicle.make ?: JSONObject.NULL)
            put("model", vehicle.model ?: JSONObject.NULL)
            put("profiles", JSONArray(vehicle.profiles))
            put("createdAt", vehicle.createdAt)
            put("updatedAt", vehicle.updatedAt)
        }
    }
    
    private fun jsonToVehicle(json: JSONObject): Vehicle {
        val profilesArray = json.getJSONArray("profiles")
        val profiles = mutableListOf<String>()
        for (i in 0 until profilesArray.length()) {
            profiles.add(profilesArray.getString(i))
        }
        
        return Vehicle(
            id = json.getString("id"),
            name = json.getString("name"),
            vehicleType = Vehicle.VehicleType.valueOf(json.getString("vehicleType")),
            make = if (json.isNull("make")) null else json.getString("make"),
            model = if (json.isNull("model")) null else json.getString("model"),
            profiles = profiles,
            createdAt = json.getLong("createdAt"),
            updatedAt = json.getLong("updatedAt")
        )
    }
    
    private fun parameterToJson(param: Parameter): JSONObject {
        return JSONObject().apply {
            put("id", param.id)
            put("name", param.name)
            put("value", param.value)
            put("description", param.description ?: JSONObject.NULL)
            put("category", param.category.name)
            put("minValue", param.minValue ?: JSONObject.NULL)
            put("maxValue", param.maxValue ?: JSONObject.NULL)
            put("allowedValues", param.allowedValues?.let { JSONArray(it) } ?: JSONObject.NULL)
            put("type", param.type.name)
        }
    }
    
    private fun jsonToParameter(json: JSONObject): Parameter {
        val allowedValues = if (json.isNull("allowedValues")) null else {
            val array = json.getJSONArray("allowedValues")
            (0 until array.length()).map { array.getString(it) }
        }
        
        return Parameter(
            id = json.getString("id"),
            name = json.getString("name"),
            value = json.getString("value"),
            description = if (json.isNull("description")) null else json.getString("description"),
            category = Parameter.ParameterCategory.valueOf(json.getString("category")),
            minValue = if (json.isNull("minValue")) null else json.getDouble("minValue"),
            maxValue = if (json.isNull("maxValue")) null else json.getDouble("maxValue"),
            allowedValues = allowedValues,
            type = Parameter.ParameterType.valueOf(json.getString("type"))
        )
    }
    
    private fun jsonDoubleList(array: JSONArray): List<Double> {
        return (0 until array.length()).map { array.getDouble(it) }
    }
}

// MARK: - Repository Pattern

/**
 * High-level repository for managing domain objects
 */
class ProfileRepository(private val storage: LocalStorage) {
    
    /**
     * Create a new profile
     */
    suspend fun createProfile(
        name: String,
        vehicleId: String? = null,
        parameters: Map<String, String> = emptyMap()
    ): Profile {
        val profile = Profile(
            name = name,
            vehicleId = vehicleId,
            parameters = parameters.toMutableMap()
        )
        
        // Load catalog and validate
        val catalog = storage.loadParameterCatalog()
        if (catalog.isNotEmpty()) {
            val validation = profile.validateParameters(catalog)
            val invalidParams = validation.filter { !it.value.isValid }
            
            if (invalidParams.isNotEmpty()) {
                val errors = invalidParams.map { "${it.key}: ${it.value.errorMessage ?: "unknown error"}" }
                throw Exception("Invalid parameters: ${errors.joinToString(", ")}")
            }
        }
        
        storage.saveProfile(profile)
        return profile
    }
    
    /**
     * Update an existing profile
     */
    suspend fun updateProfile(profile: Profile) {
        val updated = profile.copy(updatedAt = System.currentTimeMillis())
        
        // Validate parameters
        val catalog = storage.loadParameterCatalog()
        if (catalog.isNotEmpty()) {
            val validation = updated.validateParameters(catalog)
            val invalidParams = validation.filter { !it.value.isValid }
            
            if (invalidParams.isNotEmpty()) {
                val errors = invalidParams.map { "${it.key}: ${it.value.errorMessage ?: "unknown error"}" }
                throw Exception("Invalid parameters: ${errors.joinToString(", ")}")
            }
        }
        
        storage.saveProfile(updated)
    }
    
    suspend fun loadProfile(id: String): Profile? {
        return storage.loadProfile(id)
    }
    
    suspend fun loadProfilesForVehicle(vehicleId: String): List<Profile> {
        val allProfiles = storage.loadAllProfiles()
        return allProfiles.filter { it.vehicleId == vehicleId }
    }
    
    suspend fun loadAllProfiles(): List<Profile> {
        return storage.loadAllProfiles()
    }
    
    suspend fun deleteProfile(id: String) {
        storage.deleteProfile(id)
    }
    
    /**
     * Merge two profiles
     */
    suspend fun mergeProfiles(base: Profile, other: Profile): Profile {
        val merged = base.merge(other)
        storage.saveProfile(merged)
        return merged
    }
}

/**
 * Vehicle repository
 */
class VehicleRepository(private val storage: LocalStorage) {
    
    suspend fun createVehicle(name: String, type: Vehicle.VehicleType): Vehicle {
        val vehicle = Vehicle(name = name, vehicleType = type)
        storage.saveVehicle(vehicle)
        return vehicle
    }
    
    suspend fun loadAllVehicles(): List<Vehicle> {
        return storage.loadAllVehicles()
    }
    
    suspend fun loadVehicle(id: String): Vehicle? {
        return storage.loadVehicle(id)
    }
    
    suspend fun deleteVehicle(id: String) {
        // Also detach all profiles from this vehicle
        val profiles = storage.loadAllProfiles()
        profiles.filter { it.vehicleId == id }.forEach { profile ->
            val updated = profile.copy(vehicleId = null)
            storage.saveProfile(updated)
        }
        
        storage.deleteVehicle(id)
    }
    
    suspend fun attachProfile(profileId: String, vehicleId: String) {
        val vehicle = storage.loadVehicle(vehicleId)
            ?: throw Exception("Vehicle not found")
        
        if (!vehicle.profiles.contains(profileId)) {
            val updatedVehicle = vehicle.copy(
                profiles = vehicle.profiles.toMutableList().apply { add(profileId) },
                updatedAt = System.currentTimeMillis()
            )
            storage.saveVehicle(updatedVehicle)
        }
        
        // Update profile's vehicleId
        val profile = storage.loadProfile(profileId)
        if (profile != null) {
            val updatedProfile = profile.copy(
                vehicleId = vehicleId,
                updatedAt = System.currentTimeMillis()
            )
            storage.saveProfile(updatedProfile)
        }
    }
    
    suspend fun detachProfile(profileId: String, vehicleId: String) {
        val vehicle = storage.loadVehicle(vehicleId)
            ?: throw Exception("Vehicle not found")
        
        val updatedVehicle = vehicle.copy(
            profiles = vehicle.profiles.toMutableList().apply { remove(profileId) },
            updatedAt = System.currentTimeMillis()
        )
        storage.saveVehicle(updatedVehicle)
        
        // Update profile's vehicleId
        val profile = storage.loadProfile(profileId)
        if (profile != null) {
            val updatedProfile = profile.copy(
                vehicleId = null,
                updatedAt = System.currentTimeMillis()
            )
            storage.saveProfile(updatedProfile)
        }
    }
}

/**
 * Parameter catalog repository
 */
class ParameterCatalogRepository(private val storage: LocalStorage) {
    
    suspend fun saveCatalog(catalog: List<Parameter>) {
        storage.saveParameterCatalog(catalog)
    }
    
    suspend fun loadCatalog(): List<Parameter> {
        return storage.loadParameterCatalog()
    }
    
    /**
     * Get default parameter catalog with common ESC parameters
     */
    fun getDefaultCatalog(): List<Parameter> {
        return listOf(
            Parameter(
                id = "arm",
                name = "arm",
                value = "0",
                description = "Arm the ESC (enable motor)",
                category = Parameter.ParameterCategory.BASIC,
                allowedValues = listOf("0", "1"),
                type = Parameter.ParameterType.BOOLEAN
            ),
            Parameter(
                id = "throt_set",
                name = "throt_set",
                value = "0",
                description = "Throttle endpoint calibration",
                category = Parameter.ParameterCategory.BASIC,
                minValue = -100.0,
                maxValue = 100.0,
                type = Parameter.ParameterType.NUMERIC
            ),
            Parameter(
                id = "damp",
                name = "damp",
                value = "0",
                description = "Drag brake strength",
                category = Parameter.ParameterCategory.THROTTLE,
                minValue = 0.0,
                maxValue = 127.0,
                type = Parameter.ParameterType.NUMERIC
            ),
            Parameter(
                id = "timing",
                name = "timing",
                value = "15",
                description = "Motor timing advance (degrees)",
                category = Parameter.ParameterCategory.TIMING,
                minValue = 0.0,
                maxValue = 30.0,
                type = Parameter.ParameterType.NUMERIC
            ),
            Parameter(
                id = "throt_mode",
                name = "throt_mode",
                value = "0",
                description = "Throttle curve mode",
                category = Parameter.ParameterCategory.THROTTLE,
                allowedValues = listOf("0", "1", "2", "3"),
                type = Parameter.ParameterType.ENUM
            ),
            Parameter(
                id = "prot_sens",
                name = "prot_sens",
                value = "0",
                description = "Protection sensitivity",
                category = Parameter.ParameterCategory.PROTECTION,
                minValue = 0.0,
                maxValue = 10.0,
                type = Parameter.ParameterType.NUMERIC
            )
        )
    }
}