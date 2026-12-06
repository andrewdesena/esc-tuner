package com.esctuner.data

import com.esctuner.network.ConnectionState
import com.esctuner.network.Parameter
import com.esctuner.network.WiFiLinkerClient
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

/**
 * Tests for ProfileRepository and ProfileManagementState
 */
class ProfileRepositoryTest {
    
    private lateinit var repository: ProfileRepository
    private lateinit var mockClient: MockWiFiLinkerClient
    
    @Before
    fun setup() {
        repository = InMemoryProfileRepository()
        mockClient = MockWiFiLinkerClient()
    }
    
    // MARK: - Vehicle CRUD Tests
    
    @Test
    fun testCreateVehicle() = runBlocking {
        val vehicle = Vehicle(
            name = "Test Crawler",
            vehicleType = Vehicle.VehicleType.CRAWLER,
            make = "Axial",
            model = "SCX10"
        )
        
        repository.createVehicle(vehicle)
        val vehicles = repository.getAllVehicles()
        
        assertEquals(1, vehicles.size)
        assertEquals("Test Crawler", vehicles[0].name)
        assertEquals(Vehicle.VehicleType.CRAWLER, vehicles[0].vehicleType)
        assertEquals("Axial", vehicles[0].make)
        assertEquals("SCX10", vehicles[0].model)
    }
    
    @Test
    fun testGetAllVehicles() = runBlocking {
        val vehicle1 = Vehicle(name = "Vehicle 1", vehicleType = Vehicle.VehicleType.BASHER)
        val vehicle2 = Vehicle(name = "Vehicle 2", vehicleType = Vehicle.VehicleType.DRIFT)
        
        repository.createVehicle(vehicle1)
        repository.createVehicle(vehicle2)
        
        val vehicles = repository.getAllVehicles()
        assertEquals(2, vehicles.size)
    }
    
    @Test
    fun testGetVehicleById() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.RACER)
        repository.createVehicle(vehicle)
        
        val retrieved = repository.getVehicle(vehicle.id)
        assertNotNull(retrieved)
        assertEquals(vehicle.id, retrieved?.id)
        assertEquals("Test Vehicle", retrieved?.name)
    }
    
    @Test
    fun testUpdateVehicle() = runBlocking {
        val vehicle = Vehicle(name = "Original Name", vehicleType = Vehicle.VehicleType.CRAWLER)
        repository.createVehicle(vehicle)
        
        val updatedVehicle = vehicle.copy(name = "Updated Name")
        repository.updateVehicle(updatedVehicle)
        
        val updated = repository.getVehicle(vehicle.id)
        assertEquals("Updated Name", updated?.name)
    }
    
    @Test
    fun testDeleteVehicle() = runBlocking {
        val vehicle = Vehicle(name = "To Delete", vehicleType = Vehicle.VehicleType.OTHER)
        repository.createVehicle(vehicle)
        
        repository.deleteVehicle(vehicle.id)
        val vehicles = repository.getAllVehicles()
        assertEquals(0, vehicles.size)
    }
    
    // MARK: - Profile CRUD Tests
    
    @Test
    fun testCreateProfile() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.CRAWLER)
        repository.createVehicle(vehicle)
        
        val profile = Profile(
            name = "Crawler Tune",
            description = "Low speed crawling tune",
            motorSpec = Profile.MotorSpec(kv = 2050, poleCount = 14),
            parameters = mutableMapOf("throt_mode" to "2", "timing" to "15")
        )
        
        repository.createProfile(profile, vehicle.id)
        val profiles = repository.getProfiles(vehicle.id)
        
        assertEquals(1, profiles.size)
        assertEquals("Crawler Tune", profiles[0].name)
        assertEquals("Low speed crawling tune", profiles[0].description)
        assertEquals(vehicle.id, profiles[0].vehicleId)
    }
    
    @Test
    fun testGetProfilesForVehicle() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.BASHER)
        repository.createVehicle(vehicle)
        
        val profile1 = Profile(name = "Profile 1", parameters = mutableMapOf())
        val profile2 = Profile(name = "Profile 2", parameters = mutableMapOf())
        
        repository.createProfile(profile1, vehicle.id)
        repository.createProfile(profile2, vehicle.id)
        
        val profiles = repository.getProfiles(vehicle.id)
        assertEquals(2, profiles.size)
    }
    
    @Test
    fun testUpdateProfile() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.DRIFT)
        repository.createVehicle(vehicle)
        
        val profile = Profile(name = "Original", parameters = mutableMapOf("throt_mode" to "0"))
        repository.createProfile(profile, vehicle.id)
        
        val updatedProfile = profile.copy(
            name = "Updated",
            parameters = mutableMapOf("throt_mode" to "3")
        )
        repository.updateProfile(updatedProfile)
        
        val updated = repository.getProfile(profile.id)
        assertEquals("Updated", updated?.name)
        assertEquals("3", updated?.parameters["throt_mode"])
    }
    
    @Test
    fun testDeleteProfile() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.RACER)
        repository.createVehicle(vehicle)
        
        val profile = Profile(name = "To Delete", parameters = mutableMapOf())
        repository.createProfile(profile, vehicle.id)
        
        repository.deleteProfile(profile.id)
        val profiles = repository.getProfiles(vehicle.id)
        assertEquals(0, profiles.size)
    }
    
    // MARK: - Profile Switching Tests
    
    @Test
    fun testSwitchProfile() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.CRAWLER)
        repository.createVehicle(vehicle)
        
        val profile1 = Profile(name = "Profile 1", parameters = mutableMapOf("arm" to "0"))
        val profile2 = Profile(name = "Profile 2", parameters = mutableMapOf("arm" to "1"))
        
        repository.createProfile(profile1, vehicle.id)
        repository.createProfile(profile2, vehicle.id)
        
        repository.switchProfile(profile1.id, vehicle.id)
        var active = repository.getActiveProfile(vehicle.id)
        assertEquals(profile1.id, active?.id)
        
        repository.switchProfile(profile2.id, vehicle.id)
        active = repository.getActiveProfile(vehicle.id)
        assertEquals(profile2.id, active?.id)
    }
    
    @Test
    fun testGetActiveProfile() = runBlocking {
        val vehicle = Vehicle(name = "Test Vehicle", vehicleType = Vehicle.VehicleType.BASHER)
        repository.createVehicle(vehicle)
        
        val profile = Profile(name = "Active Profile", parameters = mutableMapOf())
        repository.createProfile(profile, vehicle.id)
        
        // Initially no active profile
        var active = repository.getActiveProfile(vehicle.id)
        assertNull(active)
        
        // Switch to profile
        repository.switchProfile(profile.id, vehicle.id)
        active = repository.getActiveProfile(vehicle.id)
        assertEquals(profile.id, active?.id)
    }
    
    // MARK: - Profile Management State Tests
    
    @Test
    fun testProfileManagementStateCreateVehicle() = runBlocking {
        val state = ProfileManagementState(repository)
        
        state.createVehicle("State Test Vehicle", Vehicle.VehicleType.CRAWLER, "Test", "Maker")
        
        val vehicles = state.vehicles.value
        assertEquals(1, vehicles.size)
        assertEquals("State Test Vehicle", vehicles[0].name)
    }
    
    @Test
    fun testProfileManagementStateSelectVehicle() = runBlocking {
        val state = ProfileManagementState(repository)
        val vehicle = Vehicle(name = "Select Test", vehicleType = Vehicle.VehicleType.DRIFT)
        repository.createVehicle(vehicle)
        
        state.loadVehicles()
        state.selectVehicle(vehicle)
        
        assertEquals(vehicle.id, state.selectedVehicle.value?.id)
    }
    
    @Test
    fun testProfileManagementStateCreateProfile() = runBlocking {
        val state = ProfileManagementState(repository)
        
        state.createVehicle("Profile Test", Vehicle.VehicleType.RACER)
        
        val vehicle = state.vehicles.value.first()
        state.selectVehicle(vehicle)
        
        state.createProfile(
            name = "Test Profile",
            description = "Description",
            motorSpec = Profile.MotorSpec(kv = 2050, poleCount = 14),
            parameters = mapOf("arm" to "0")
        )
        
        assertEquals(1, state.profiles.value.size)
        assertEquals("Test Profile", state.profiles.value[0].name)
    }
    
    @Test
    fun testProfileManagementStateSwitchProfile() = runBlocking {
        // Connect client first
        mockClient.connect()
        
        val state = ProfileManagementState(repository)
        state.createVehicle("Switch Test", Vehicle.VehicleType.CRAWLER)
        
        val vehicle = state.vehicles.value.first()
        state.selectVehicle(vehicle)
        
        val profile1 = Profile(name = "Profile 1", parameters = mutableMapOf("arm" to "0"))
        val profile2 = Profile(name = "Profile 2", parameters = mutableMapOf("arm" to "1"))
        
        repository.createProfile(profile1, vehicle.id)
        repository.createProfile(profile2, vehicle.id)
        
        state.selectVehicle(vehicle)
        
        state.switchProfile(profile1, mockClient)
        assertEquals(profile1.id, state.activeProfile.value?.id)
        
        // Verify parameters were applied to client
        val param = mockClient.getParameter("arm")
        assertEquals("0", param.value)
        
        state.switchProfile(profile2, mockClient)
        assertEquals(profile2.id, state.activeProfile.value?.id)
        
        val param2 = mockClient.getParameter("arm")
        assertEquals("1", param2.value)
    }
    
    @Test
    fun testCaptureCurrentParameters() = runBlocking {
        mockClient.connect()
        
        val state = ProfileManagementState(repository)
        val params = state.captureCurrentParameters(mockClient)
        
        assertTrue(params.isNotEmpty())
        assertNotNull(params["arm"])
        assertNotNull(params["throt_set"])
    }
    
    // MARK: - Integration Tests
    
    @Test
    fun testFullWorkflow() = runBlocking {
        // Connect to client
        mockClient.connect()
        
        val state = ProfileManagementState(repository)
        
        // Create vehicle
        state.createVehicle("Workflow Test", Vehicle.VehicleType.BASHER, "Traxxas", "Slash")
        
        val vehicle = state.vehicles.value.first()
        state.selectVehicle(vehicle)
        
        // Create first profile
        state.createProfile(
            name = "Bash Tune",
            description = "High power bash tune",
            motorSpec = Profile.MotorSpec(kv = 2050, poleCount = 14),
            parameters = mapOf("throt_mode" to "3", "timing" to "25")
        )
        
        assertEquals(1, state.profiles.value.size)
        
        // Create second profile
        state.createProfile(
            name = "Conservative Tune",
            description = "Safe tuning for new battery",
            motorSpec = Profile.MotorSpec(kv = 2050, poleCount = 14),
            parameters = mapOf("throt_mode" to "1", "timing" to "15")
        )
        
        assertEquals(2, state.profiles.value.size)
        
        // Switch between profiles
        val profile1 = state.profiles.value.first()
        val profile2 = state.profiles.value.last()
        
        state.switchProfile(profile1, mockClient)
        assertEquals("Bash Tune", state.activeProfile.value?.name)
        
        state.switchProfile(profile2, mockClient)
        assertEquals("Conservative Tune", state.activeProfile.value?.name)
        
        // Verify parameters were applied
        val armParam = mockClient.getParameter("arm")
        assertNotNull(armParam)
    }
}