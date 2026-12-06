package com.esctuner.services

import android.content.Context
import com.esctuner.network.Profile
import org.json.JSONArray
import org.json.JSONObject

/**
 * Service for managing local profile storage using SharedPreferences
 */
class ProfileStorageService(private val context: Context) {
    
    companion object {
        private const val PREFS_NAME = "esctuner_profiles"
        private const val KEY_PROFILES = "profiles"
    }
    
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    
    /**
     * Get all stored profiles
     */
    fun getAllProfiles(): List<Profile> {
        val jsonString = prefs.getString(KEY_PROFILES, "[]") ?: "[]"
        
        return try {
            val jsonArray = JSONArray(jsonString)
            val profiles = mutableListOf<Profile>()
            
            for (i in 0 until jsonArray.length()) {
                val profileJson = jsonArray.getJSONObject(i)
                val profile = parseProfileFromJson(profileJson)
                profiles.add(profile)
            }
            
            profiles
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    /**
     * Save a profile
     */
    fun saveProfile(profile: Profile) {
        val profiles = getAllProfiles().toMutableList()
        
        // Update existing or add new
        val existingIndex = profiles.indexOfFirst { it.id == profile.id }
        if (existingIndex >= 0) {
            profiles[existingIndex] = profile
        } else {
            profiles.add(profile)
        }
        
        saveProfiles(profiles)
    }
    
    /**
     * Delete a profile
     */
    fun deleteProfile(id: String) {
        val profiles = getAllProfiles().toMutableList()
        profiles.removeAll { it.id == id }
        saveProfiles(profiles)
    }
    
    /**
     * Get profile by ID
     */
    fun getProfile(id: String): Profile? {
        return getAllProfiles().firstOrNull { it.id == id }
    }
    
    /**
     * Clear all profiles
     */
    fun clearAllProfiles() {
        prefs.edit().remove(KEY_PROFILES).apply()
    }
    
    /**
     * Save multiple profiles
     */
    private fun saveProfiles(profiles: List<Profile>) {
        val jsonArray = JSONArray()
        
        profiles.forEach { profile ->
            val profileJson = JSONObject()
            profileJson.put("id", profile.id)
            profileJson.put("name", profile.name)
            profileJson.put("description", profile.description)
            profileJson.put("createdAt", profile.createdAt)
            profileJson.put("updatedAt", profile.updatedAt)
            
            // Motor spec
            val motorSpecJson = JSONObject()
            motorSpecJson.put("kv", profile.motorSpec.kv)
            motorSpecJson.put("poleCount", profile.motorSpec.poleCount)
            profileJson.put("motorSpec", motorSpecJson)
            
            // Vehicle ID (optional)
            profile.vehicleId?.let {
                profileJson.put("vehicleId", it)
            }
            
            // Parameters
            val parametersJson = JSONObject()
            profile.parameters.forEach { (key, value) ->
                parametersJson.put(key, value)
            }
            profileJson.put("parameters", parametersJson)
            
            jsonArray.put(profileJson)
        }
        
        prefs.edit().putString(KEY_PROFILES, jsonArray.toString()).apply()
    }
    
    /**
     * Parse a profile from JSON object
     */
    private fun parseProfileFromJson(json: JSONObject): Profile {
        val motorSpecJson = json.getJSONObject("motorSpec")
        val motorSpec = Profile.MotorSpec(
            kv = motorSpecJson.getInt("kv"),
            poleCount = motorSpecJson.getInt("poleCount")
        )
        
        val parametersJson = json.getJSONObject("parameters")
        val parameters = mutableMapOf<String, String>()
        for (key in parametersJson.keys()) {
            parameters[key] = parametersJson.getString(key)
        }
        
        return Profile(
            id = json.getString("id"),
            name = json.getString("name"),
            description = json.optString("description", ""),
            motorSpec = motorSpec,
            vehicleId = json.optString("vehicleId", null),
            parameters = parameters,
            createdAt = json.optLong("createdAt", System.currentTimeMillis()),
            updatedAt = json.optLong("updatedAt", System.currentTimeMillis())
        )
    }
}