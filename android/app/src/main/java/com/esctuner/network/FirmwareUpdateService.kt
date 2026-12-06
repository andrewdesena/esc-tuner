package com.esctuner.network

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale

// MARK: - Firmware Update Domain Models

/**
 * GitHub Release asset
 */
data class FirmwareAsset(
    val id: Int,
    val name: String,
    val size: Int,
    val downloadCount: Int,
    val browserDownloadUrl: String
) {
    companion object {
        fun fromJson(json: JSONObject): FirmwareAsset {
            return FirmwareAsset(
                id = json.getInt("id"),
                name = json.getString("name"),
                size = json.getInt("size"),
                downloadCount = json.getInt("download_count"),
                browserDownloadUrl = json.getString("browser_download_url")
            )
        }
    }
}

/**
 * GitHub Release
 */
data class GitHubRelease(
    val id: Int,
    val tagName: String,
    val name: String,
    val publishedAt: String,
    val body: String,
    val assets: List<FirmwareAsset>,
    val htmlUrl: String
) {
    companion object {
        fun fromJson(json: JSONObject): GitHubRelease {
            val assetsArray = json.getJSONArray("assets")
            val assets = mutableListOf<FirmwareAsset>()
            
            for (i in 0 until assetsArray.length()) {
                assets.add(FirmwareAsset.fromJson(assetsArray.getJSONObject(i)))
            }
            
            return GitHubRelease(
                id = json.getInt("id"),
                tagName = json.getString("tag_name"),
                name = json.getString("name"),
                publishedAt = json.getString("published_at"),
                body = json.getString("body"),
                assets = assets,
                htmlUrl = json.getString("html_url")
            )
        }
    }
    
    /**
     * Extract version number from tag name (e.g., "rel17" -> 17)
     */
    fun getVersionNumber(): Int? {
        // Match patterns like "rel17", "v1.2.3", etc.
        val regex = Regex("""^(?:rel|v)(\d+)""", RegexOption.IGNORE_CASE)
        val match = regex.find(tagName)
        return match?.groupValues?.getOrNull(1)?.toIntOrNull()
    }
    
    /**
     * Find firmware binary assets (exclude bootloader files)
     */
    fun getFirmwareAssets(): List<FirmwareAsset> {
        return assets.filter { asset ->
            !asset.name.contains("BOOT") && asset.name.endsWith(".bin")
        }
    }
}

/**
 * Firmware update alert state
 */
sealed class FirmwareUpdateState {
    object Idle : FirmwareUpdateState()
    object Checking : FirmwareUpdateState()
    object UpToDate : FirmwareUpdateState()
    data class UpdateAvailable(val release: GitHubRelease) : FirmwareUpdateState()
    data class Error(val message: String) : FirmwareUpdateState()
}

/**
 * Version comparison result
 */
enum class VersionComparison {
    OLDER, SAME, NEWER
}

// MARK: - Firmware Update Service Interface

/**
 * Abstract interface for checking firmware updates
 */
interface FirmwareUpdateService {
    /**
     * Check for new firmware releases
     */
    suspend fun checkForUpdates(): FirmwareUpdateState
    
    /**
     * Get the latest release
     */
    suspend fun getLatestRelease(): GitHubRelease?
    
    /**
     * Compare current version with latest release
     */
    fun compareVersions(current: String, latest: String): VersionComparison
    
    /**
     * Update state flow
     */
    val updateState: StateFlow<FirmwareUpdateState>
}

// MARK: - GitHub API Implementation

/**
 * Real GitHub API client for checking firmware updates
 */
class GitHubFirmwareUpdateService : FirmwareUpdateService {
    private val repoOwner = "neoxic"
    private val repoName = "ESCape32"
    
    private val _updateState = MutableStateFlow<FirmwareUpdateState>(FirmwareUpdateState.Idle)
    override val updateState: StateFlow<FirmwareUpdateState> = _updateState.asStateFlow()
    
    /**
     * Check for new firmware releases
     */
    override suspend fun checkForUpdates(): FirmwareUpdateState {
        _updateState.value = FirmwareUpdateState.Checking
        
        return try {
            val latestRelease = getLatestRelease()
                ?: return FirmwareUpdateState.Error("No releases found").also {
                    _updateState.value = it
                }
            
            // For demo purposes, we'll simulate that current version is older
            // In real app, you'd get current version from ESC via WiFi Linker
            val state = FirmwareUpdateState.UpdateAvailable(latestRelease)
            _updateState.value = state
            state
            
        } catch (e: Exception) {
            val state = FirmwareUpdateState.Error(e.message ?: "Unknown error")
            _updateState.value = state
            state
        }
    }
    
    /**
     * Get the latest release from GitHub API
     */
    override suspend fun getLatestRelease(): GitHubRelease? {
        val urlString = "https://api.github.com/repos/$repoOwner/$repoName/releases"
        val url = URL(urlString)
        val connection = url.openConnection() as HttpURLConnection
        
        return try {
            connection.requestMethod = "GET"
            connection.setRequestProperty("Accept", "application/vnd.github.v3+json")
            connection.setRequestProperty("User-Agent", "ESC-Tuner/1.0")
            connection.connectTimeout = 10000
            connection.readTimeout = 10000
            
            val responseCode = connection.responseCode
            if (responseCode != HttpURLConnection.HTTP_OK) {
                throw Exception("GitHub API request failed with code: $responseCode")
            }
            
            val response = connection.inputStream.bufferedReader().use { it.readText() }
            val releasesArray = JSONArray(response)
            
            if (releasesArray.length() == 0) {
                return null
            }
            
            // Return the first release (most recent)
            GitHubRelease.fromJson(releasesArray.getJSONObject(0))
            
        } finally {
            connection.disconnect()
        }
    }
    
    /**
     * Compare version strings and determine if update is available
     */
    override fun compareVersions(current: String, latest: String): VersionComparison {
        // Extract version numbers from strings
        fun extractVersion(string: String): Int? {
            val regex = Regex("""(\d+)""")
            val match = regex.find(string)
            return match?.value?.toIntOrNull()
        }
        
        val currentVersion = extractVersion(current)
        val latestVersion = extractVersion(latest)
        
        if (currentVersion == null || latestVersion == null) {
            return VersionComparison.SAME // Can't compare, assume same
        }
        
        return when {
            currentVersion < latestVersion -> VersionComparison.OLDER
            currentVersion > latestVersion -> VersionComparison.NEWER
            else -> VersionComparison.SAME
        }
    }
}

/**
 * Mock firmware update service for testing without network
 */
class MockFirmwareUpdateService : FirmwareUpdateService {
    private val _updateState = MutableStateFlow<FirmwareUpdateState>(FirmwareUpdateState.Idle)
    override val updateState: StateFlow<FirmwareUpdateState> = _updateState.asStateFlow()
    
    var mockReleases: List<GitHubRelease> = emptyList()
    var shouldThrowError = false
    
    override suspend fun checkForUpdates(): FirmwareUpdateState {
        _updateState.value = FirmwareUpdateState.Checking
        
        if (shouldThrowError) {
            val state = FirmwareUpdateState.Error("Mock network error")
            _updateState.value = state
            return state
        }
        
        val latestRelease = mockReleases.firstOrNull()
            ?: return FirmwareUpdateState.UpToDate.also { _updateState.value = it }
        
        val state = FirmwareUpdateState.UpdateAvailable(latestRelease)
        _updateState.value = state
        return state
    }
    
    override suspend fun getLatestRelease(): GitHubRelease? {
        if (shouldThrowError) {
            throw Exception("Mock error")
        }
        return mockReleases.firstOrNull()
    }
    
    override fun compareVersions(current: String, latest: String): VersionComparison {
        // Simple mock implementation
        return if (current == latest) VersionComparison.SAME
        else if (current < latest) VersionComparison.OLDER
        else VersionComparison.NEWER
    }
}

/**
 * Firmware update view model for UI integration
 */
class FirmwareUpdateViewModel(
    private val firmwareService: FirmwareUpdateService = GitHubFirmwareUpdateService()
) {
    val updateState: StateFlow<FirmwareUpdateState> = firmwareService.updateState
    
    suspend fun checkForUpdates(): FirmwareUpdateState {
        return firmwareService.checkForUpdates()
    }
    
    fun shouldShowAlert(state: FirmwareUpdateState): Boolean {
        return when (state) {
            is FirmwareUpdateState.UpdateAvailable -> true
            is FirmwareUpdateState.Error -> true
            else -> false
        }
    }
    
    fun getCurrentRelease(state: FirmwareUpdateState): GitHubRelease? {
        return when (state) {
            is FirmwareUpdateState.UpdateAvailable -> state.release
            else -> null
        }
    }
    
    fun getErrorMessage(state: FirmwareUpdateState): String? {
        return when (state) {
            is FirmwareUpdateState.Error -> state.message
            else -> null
        }
    }
}
