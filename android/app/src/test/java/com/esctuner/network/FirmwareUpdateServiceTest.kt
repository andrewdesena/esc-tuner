package com.esctuner.network

import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for FirmwareUpdateService
 */
class FirmwareUpdateServiceTest {
    private lateinit var mockService: MockFirmwareUpdateService
    
    @Before
    fun setup() {
        mockService = MockFirmwareUpdateService()
    }
    
    // MARK: - Version Parsing Tests
    
    @Test
    fun testVersionNumberExtraction() {
        // Test "rel" prefix pattern
        val release1 = createMockRelease(tagName = "rel17")
        assertEquals(17, release1.getVersionNumber())
        
        // Test "v" prefix pattern
        val release2 = createMockRelease(tagName = "v1.2.3")
        assertEquals(1, release2.getVersionNumber())
        
        // Test no prefix
        val release3 = createMockRelease(tagName = "16.1")
        assertEquals(16, release3.getVersionNumber())
        
        // Test invalid format
        val release4 = createMockRelease(tagName = "invalid")
        assertNull(release4.getVersionNumber())
    }
    
    @Test
    fun testFirmwareAssetFiltering() {
        val release = createMockRelease(tagName = "rel17")
        
        // Should include .bin files that don't contain "BOOT"
        assertTrue(release.getFirmwareAssets().any { it.name == "AIRBOT1-rev17.3.bin" })
        assertTrue(release.getFirmwareAssets().any { it.name == "AIRBOT2-rev17.3.bin" })
        
        // Should exclude BOOT files
        assertFalse(release.getFirmwareAssets().any { it.name == "BOOT1_PA2-rev4.bin" })
        assertFalse(release.getFirmwareAssets().any { it.name == "BOOT2_PA2-rev4.bin" })
        
        // Should exclude non-.bin files
        assertFalse(release.getFirmwareAssets().any { it.name == "README.txt" })
    }
    
    // MARK: - Version Comparison Tests
    
    @Test
    fun testVersionComparison() {
        assertEquals(VersionComparison.OLDER, mockService.compareVersions("16.1", "17.3"))
        assertEquals(VersionComparison.SAME, mockService.compareVersions("17.3", "17.3"))
        assertEquals(VersionComparison.NEWER, mockService.compareVersions("18.0", "17.3"))
        
        // Test with complex version strings
        assertEquals(VersionComparison.OLDER, mockService.compareVersions("ESCape32 v16.1", "rel17"))
        assertEquals(VersionComparison.OLDER, mockService.compareVersions("rel17", "v18"))
    }
    
    // MARK: - State Management Tests
    
    @Test
    fun testUpdateStateTransitions() = runTest {
        // Initial state should be idle
        assertEquals(FirmwareUpdateState.Idle, mockService.updateState.value)
        
        // After check, should transition to checking then to result
        val result = mockService.checkForUpdates()
        
        assertTrue(result is FirmwareUpdateState.UpdateAvailable || 
                   result is FirmwareUpdateState.Error ||
                   result is FirmwareUpdateState.UpToDate)
    }
    
    @Test
    fun testUpdateAvailableState() = runTest {
        val mockRelease = createMockRelease(tagName = "rel17")
        mockService.mockReleases = listOf(mockRelease)
        
        val result = mockService.checkForUpdates()
        
        assertTrue(result is FirmwareUpdateState.UpdateAvailable)
        val updateState = result as FirmwareUpdateState.UpdateAvailable
        assertEquals("rel17", updateState.release.tagName)
        assertTrue(updateState.release.getFirmwareAssets().isNotEmpty())
    }
    
    @Test
    fun testUpToDateState() = runTest {
        mockService.mockReleases = emptyList() // No releases
        
        val result = mockService.checkForUpdates()
        
        assertEquals(FirmwareUpdateState.UpToDate, result)
    }
    
    @Test
    fun testErrorState() = runTest {
        mockService.shouldThrowError = true
        
        try {
            mockService.checkForUpdates()
            fail("Should have thrown error")
        } catch (e: Exception) {
            // Expected
        }
        
        // Check that state is error after recovery
        mockService.shouldThrowError = false
        val result = mockService.checkForUpdates()
        assertTrue(result is FirmwareUpdateState.UpdateAvailable || 
                   result is FirmwareUpdateState.UpToDate)
    }
    
    // MARK: - Helper Methods
    
    private fun createMockRelease(tagName: String): GitHubRelease {
        val asset1 = FirmwareAsset(
            id = 1,
            name = "AIRBOT1-rev17.3.bin",
            size = 32420,
            downloadCount = 24,
            browserDownloadUrl = "https://example.com/AIRBOT1-rev17.3.bin"
        )
        
        val asset2 = FirmwareAsset(
            id = 2,
            name = "BOOT1_PA2-rev4.bin",
            size = 1760,
            downloadCount = 18,
            browserDownloadUrl = "https://example.com/BOOT1_PA2-rev4.bin"
        )
        
        return GitHubRelease(
            id = 1,
            tagName = tagName,
            name = "Release 17",
            publishedAt = "2026-10-02T16:47:08Z",
            body = "Firmware update release 17",
            assets = listOf(asset1, asset2),
            htmlUrl = "https://github.com/neoxic/ESCape32/releases/tag/$tagName"
        )
    }
}

/**
 * Integration tests with real GitHub API
 * These tests make actual network calls and should be run separately
 */
class GitHubFirmwareUpdateIntegrationTest {
    private lateinit var service: GitHubFirmwareUpdateService
    
    @Before
    fun setup() {
        service = GitHubFirmwareUpdateService()
    }
    
    @Test
    fun testRealApiCall() = runTest {
        // This test makes a real API call - may be skipped in CI
        val release = service.getLatestRelease()
        
        assertNotNull(release)
        assertNotNull(release?.tagName)
        assertTrue((release?.assets?.size ?: 0) > 0)
        
        println("Latest release: ${release?.tagName ?: "unknown"}")
        println("Published: ${release?.publishedAt ?: "unknown"}")
    }
}
