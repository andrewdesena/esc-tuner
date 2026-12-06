package com.esctuner.services

import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import com.esctuner.network.Profile
import org.json.JSONObject
import org.json.JSONException
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.*

/**
 * Service for exporting and importing profiles as JSON files
 */
class ProfileExportImportService(private val context: Context) {
    
    companion object {
        private const val TAG = "ProfileExportImport"
        private const val JSON_VERSION = "1.0"
    }
    
    /**
     * Export a profile to JSON string
     */
    fun exportProfileToJson(profile: Profile): String {
        val jsonObject = JSONObject()
        
        try {
            jsonObject.put("version", JSON_VERSION)
            jsonObject.put("id", profile.id)
            jsonObject.put("name", profile.name)
            jsonObject.put("description", profile.description)
            jsonObject.put("createdAt", profile.createdAt)
            jsonObject.put("updatedAt", profile.updatedAt)
            
            // Motor spec
            val motorSpecJson = JSONObject()
            motorSpecJson.put("kv", profile.motorSpec.kv)
            motorSpecJson.put("poleCount", profile.motorSpec.poleCount)
            jsonObject.put("motorSpec", motorSpecJson)
            
            // Vehicle ID (optional)
            profile.vehicleId?.let {
                jsonObject.put("vehicleId", it)
            }
            
            // Parameters
            val parametersJson = JSONObject()
            profile.parameters.forEach { (key, value) ->
                parametersJson.put(key, value)
            }
            jsonObject.put("parameters", parametersJson)
            
        } catch (e: JSONException) {
            throw ProfileExportException("Failed to create JSON: ${e.message}", e)
        }
        
        return jsonObject.toString(2) // Pretty print with 2-space indent
    }
    
    /**
     * Export a profile to a JSON file
     */
    fun exportProfileToFile(profile: Profile, outputFile: File): File {
        try {
            val jsonString = exportProfileToJson(profile)
            FileOutputStream(outputFile).use { it.write(jsonString.toByteArray()) }
            return outputFile
        } catch (e: Exception) {
            throw ProfileExportException("Failed to write file: ${e.message}", e)
        }
    }
    
    /**
     * Export a profile to a temporary file for sharing
     */
    fun exportProfileToTempFile(profile: Profile): File {
        val timestamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.getDefault()).format(Date())
        val fileName = "ESCTuner_${profile.name}_${timestamp}.json"
        val tempFile = File(context.cacheDir, fileName)
        
        return exportProfileToFile(profile, tempFile)
    }
    
    /**
     * Import a profile from JSON string
     */
    fun importProfileFromJson(jsonString: String): Profile {
        try {
            val jsonObject = JSONObject(jsonString)
            
            // Check version
            val version = jsonObject.optString("version", "1.0")
            if (version != JSON_VERSION) {
                throw ProfileExportException("Unsupported JSON version: $version")
            }
            
            // Parse motor spec
            val motorSpecJson = jsonObject.getJSONObject("motorSpec")
            val motorSpec = Profile.MotorSpec(
                kv = motorSpecJson.getInt("kv"),
                poleCount = motorSpecJson.getInt("poleCount")
            )
            
            // Parse parameters
            val parametersJson = jsonObject.getJSONObject("parameters")
            val parameters = mutableMapOf<String, String>()
            for (key in parametersJson.keys()) {
                parameters[key] = parametersJson.getString(key)
            }
            
            // Parse profile
            val profile = Profile(
                id = jsonObject.getString("id"),
                name = jsonObject.getString("name"),
                description = jsonObject.optString("description", ""),
                motorSpec = motorSpec,
                vehicleId = jsonObject.optString("vehicleId", null),
                parameters = parameters,
                createdAt = jsonObject.optLong("createdAt", System.currentTimeMillis()),
                updatedAt = jsonObject.optLong("updatedAt", System.currentTimeMillis())
            )
            
            return profile
            
        } catch (e: JSONException) {
            throw ProfileExportException("Failed to parse JSON: ${e.message}", e)
        }
    }
    
    /**
     * Import a profile from a JSON file
     */
    fun importProfileFromFile(file: File): Profile {
        try {
            val jsonString = file.readText()
            return importProfileFromJson(jsonString)
        } catch (e: Exception) {
            throw ProfileExportException("Failed to read file: ${e.message}", e)
        }
    }
    
    /**
     * Validate that a string contains valid profile JSON
     */
    fun validateProfileJson(jsonString: String): Boolean {
        return try {
            importProfileFromJson(jsonString)
            true
        } catch (e: Exception) {
            false
        }
    }
    
    /**
     * Share a profile file using Android share intent
     */
    fun shareProfile(profile: Profile) {
        val file = exportProfileToTempFile(profile)
        val uri = FileProvider.getUriForFile(
            context,
            "${context.packageName}.fileprovider",
            file
        )
        
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "application/json"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, "ESC Tuner Profile: ${profile.name}")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        
        context.startActivity(Intent.createChooser(shareIntent, "Share Profile"))
    }
}

/**
 * Exception thrown when profile export/import fails
 */
class ProfileExportException(message: String, cause: Throwable? = null) : Exception(message, cause)