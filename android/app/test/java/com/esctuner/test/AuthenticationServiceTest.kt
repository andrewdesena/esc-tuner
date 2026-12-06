package com.esctuner.test

import com.esctuner.auth.*
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for the Authentication System (Task #9)
 * 
 * These tests cover:
 * - Account creation with validation
 * - Login/logout flow
 * - Session management and expiry
 * - Password hashing and validation
 * - Email validation
 * - Anonymous/local-only mode
 */
class AuthenticationServiceTest {
    
    private lateinit var mockService: MockAuthenticationService
    
    @Before
    fun setUp() {
        mockService = MockAuthenticationService()
    }
    
    // MARK: - Account Creation Tests
    
    @Test
    fun testCreateAccount() = runBlocking {
        val account = mockService.createAccount(
            email = "newuser@test.com",
            password = "securepassword123",
            displayName = "New User"
        )
        
        assertEquals("newuser@test.com", account.email)
        assertEquals("New User", account.displayName)
        assertFalse(account.passwordHash.isEmpty())
        
        // Should be auto-logged in
        assertTrue(mockService.isAuthenticated)
        assertNotNull(mockService.currentSession)
    }
    
    @Test
    fun testCreateAccountInvalidEmail() = runBlocking {
        try {
            mockService.createAccount(
                email = "not-an-email",
                password = "securepassword123",
                displayName = null
            )
            fail("Should have thrown InvalidEmail error")
        } catch (e: AuthenticationError.InvalidEmail) {
            assertEquals("Please enter a valid email address", e.message)
        }
    }
    
    @Test
    fun testCreateAccountWeakPassword() = runBlocking {
        try {
            mockService.createAccount(
                email = "test@test.com",
                password = "short",
                displayName = null
            )
            fail("Should have thrown WeakPassword error")
        } catch (e: AuthenticationError.WeakPassword) {
            assertEquals("Password must be at least 8 characters", e.message)
        }
    }
    
    @Test
    fun testCreateAccountDuplicateEmail() = runBlocking {
        // Create first account
        mockService.createAccount(
            email = "duplicate@test.com",
            password = "password123",
            displayName = null
        )
        
        // Try to create duplicate
        try {
            mockService.createAccount(
                email = "duplicate@test.com",
                password = "password456",
                displayName = null
            )
            fail("Should have thrown EmailAlreadyExists error")
        } catch (e: AuthenticationError.EmailAlreadyExists) {
            assertEquals("An account with this email already exists", e.message)
        }
    }
    
    @Test
    fun testCreateAccountCaseInsensitiveEmail() = runBlocking {
        // Create account with lowercase email
        mockService.createAccount(
            email = "case@test.com",
            password = "password123",
            displayName = null
        )
        
        // Try to create with uppercase - should fail (case-insensitive check)
        try {
            mockService.createAccount(
                email = "CASE@TEST.COM",
                password = "password456",
                displayName = null
            )
            fail("Should have thrown EmailAlreadyExists error")
        } catch (e: AuthenticationError.EmailAlreadyExists) {
            assertEquals("An account with this email already exists", e.message)
        }
    }
    
    // MARK: - Login Tests
    
    @Test
    fun testLoginWithExistingAccount() = runBlocking {
        // Create account first
        mockService.createAccount(
            email = "login@test.com",
            password = "password123",
            displayName = "Login User"
        )
        
        // Log out
        mockService.logout()
        assertFalse(mockService.isAuthenticated)
        
        // Log back in
        val session = mockService.login(email = "login@test.com", password = "password123")
        
        assertTrue(mockService.isAuthenticated)
        assertEquals("login@test.com", session.email)
        assertFalse(session.isExpired())
    }
    
    @Test
    fun testLoginInvalidCredentials() = runBlocking {
        try {
            mockService.login(email = "nonexistent@test.com", password = "wrongpassword")
            fail("Should have thrown InvalidCredentials error")
        } catch (e: AuthenticationError.InvalidCredentials) {
            assertEquals("Invalid email or password", e.message)
        }
    }
    
    @Test
    fun testLoginWrongPassword() = runBlocking {
        // Create account
        mockService.createAccount(
            email = "wrongpw@test.com",
            password = "correctpassword",
            displayName = null
        )
        
        // Log out
        mockService.logout()
        
        // Try wrong password
        try {
            mockService.login(email = "wrongpw@test.com", password = "wrongpassword")
            fail("Should have thrown InvalidCredentials error")
        } catch (e: AuthenticationError.InvalidCredentials) {
            assertEquals("Invalid email or password", e.message)
        }
    }
    
    @Test
    fun testLoginEmailCaseInsensitive() = runBlocking {
        // Create account
        mockService.createAccount(
            email = "casing@test.com",
            password = "password123",
            displayName = null
        )
        
        // Log out
        mockService.logout()
        
        // Login with different case
        val session = mockService.login(email = "CASING@TEST.COM", password = "password123")
        
        assertTrue(mockService.isAuthenticated)
        assertEquals("casing@test.com", session.email) // Should be normalized to lowercase
    }
    
    // MARK: - Logout Tests
    
    @Test
    fun testLogout() = runBlocking {
        // Create and login
        mockService.createAccount(
            email = "logout@test.com",
            password = "password123",
            displayName = null
        )
        
        assertTrue(mockService.isAuthenticated)
        
        // Logout
        mockService.logout()
        
        assertFalse(mockService.isAuthenticated)
        assertNull(mockService.currentSession)
    }
    
    @Test
    fun testLogoutWhenNotAuthenticated() = runBlocking {
        // Should not throw when already logged out
        mockService.logout()
        assertFalse(mockService.isAuthenticated)
    }
    
    // MARK: - Session Management Tests
    
    @Test
    fun testSessionExpiry() {
        // Create session that expired 1 minute ago
        val session = Session(
            userId = "test-id",
            email = "expired@test.com",
            accessToken = "token",
            refreshToken = "refresh",
            expiresAt = System.currentTimeMillis() - 60 * 1000 // Expired 1 minute ago
        )
        
        assertTrue(session.isExpired())
    }
    
    @Test
    fun testSessionNeedsRefresh() {
        // Session expiring in 3 minutes should need refresh
        val session = Session(
            userId = "test-id",
            email = "refresh@test.com",
            accessToken = "token",
            refreshToken = "refresh",
            expiresAt = System.currentTimeMillis() + 3 * 60 * 1000 // 3 minutes from now
        )
        
        assertTrue(session.needsRefresh())
        assertFalse(session.isExpired())
    }
    
    @Test
    fun testSessionDoesNotNeedRefresh() {
        // Session expiring in 1 hour should not need refresh
        val session = Session(
            userId = "test-id",
            email = "fresh@test.com",
            accessToken = "token",
            refreshToken = "refresh",
            expiresAt = System.currentTimeMillis() + 60 * 60 * 1000 // 1 hour from now
        )
        
        assertFalse(session.needsRefresh())
        assertFalse(session.isExpired())
    }
    
    @Test
    fun testRefreshSession() = runBlocking {
        // Create account
        mockService.createAccount(
            email = "refresh@test.com",
            password = "password123",
            displayName = null
        )
        
        // Refresh session
        val newSession = mockService.refreshSession()
        
        assertTrue(mockService.isAuthenticated)
        assertEquals("refresh@test.com", newSession.email)
        assertFalse(newSession.isExpired())
    }
    
    @Test
    fun testRefreshSessionWhenNotAuthenticated() = runBlocking {
        try {
            mockService.refreshSession()
            fail("Should have thrown SessionExpired error")
        } catch (e: AuthenticationError.SessionExpired) {
            assertEquals("Your session has expired. Please log in again.", e.message)
        }
    }
    
    // MARK: - Account Lookup Tests
    
    @Test
    fun testGetAccountById() = runBlocking {
        val createdAccount = mockService.createAccount(
            email = "lookup@test.com",
            password = "password123",
            displayName = "Lookup User"
        )
        
        val fetchedAccount = mockService.getAccount(id = createdAccount.id)
        
        assertNotNull(fetchedAccount)
        assertEquals("lookup@test.com", fetchedAccount?.email)
        assertEquals("Lookup User", fetchedAccount?.displayName)
    }
    
    @Test
    fun testGetAccountByIdNotFound() = runBlocking {
        val account = mockService.getAccount(id = "nonexistent-id")
        assertNull(account)
    }
    
    // MARK: - Pre-populated Test Account Tests
    
    @Test
    fun testPrepopulatedTestAccount() = runBlocking {
        // Mock service comes with a pre-populated test account
        val session = mockService.login(email = "test@esctuner.com", password = "password123")
        
        assertTrue(mockService.isAuthenticated)
        assertEquals("test@esctuner.com", session.email)
    }
    
    // MARK: - Cloud Feature Availability Tests
    
    @Test
    fun testCloudFeatureAvailabilityWhenAuthenticated() = runBlocking {
        mockService.createAccount(
            email = "cloud@test.com",
            password = "password123",
            displayName = null
        )
        
        val availability = mockService.checkCloudFeatureAvailability()
        assertTrue(availability.isAvailable)
    }
    
    @Test
    fun testCloudFeatureAvailabilityWhenNotAuthenticated() = runBlocking {
        mockService.logout()
        
        val availability = mockService.checkCloudFeatureAvailability()
        assertFalse(availability.isAvailable)
    }
}

// MARK: - Password Hasher Tests

class PasswordHasherTest {
    
    @Test
    fun testPasswordHashing() {
        val password = "mySecurePassword123"
        val hash = PasswordHasher.hash(password)
        
        assertFalse(hash.isEmpty())
        assertNotEquals(password, hash)
        
        // Same password should produce same hash
        val hash2 = PasswordHasher.hash(password)
        assertEquals(hash, hash2)
    }
    
    @Test
    fun testPasswordVerification() {
        val password = "testPassword123"
        val hash = PasswordHasher.hash(password)
        
        assertTrue(PasswordHasher.verify(password, hash))
        assertFalse(PasswordHasher.verify("wrongPassword", hash))
    }
    
    @Test
    fun testPasswordStrengthValidation() {
        // Valid passwords (8+ chars)
        assertTrue(PasswordHasher.validateStrength("password123"))
        assertTrue(PasswordHasher.validateStrength("12345678"))
        assertTrue(PasswordHasher.validateStrength("aB3eFgH1"))
        
        // Note: passwords with special characters work fine, just avoid Kotlin string interpolation chars
        
        // Invalid passwords (< 8 chars)
        assertFalse(PasswordHasher.validateStrength("short"))
        assertFalse(PasswordHasher.validateStrength("1234567"))
        assertFalse(PasswordHasher.validateStrength(""))
    }
    
    @Test
    fun testEmailValidation() {
        // Valid emails
        assertTrue(PasswordHasher.validateEmail("user@example.com"))
        assertTrue(PasswordHasher.validateEmail("user.name@domain.co.uk"))
        assertTrue(PasswordHasher.validateEmail("user+tag@example.com"))
        
        // Invalid emails
        assertFalse(PasswordHasher.validateEmail("not-an-email"))
        assertFalse(PasswordHasher.validateEmail("@example.com"))
        assertFalse(PasswordHasher.validateEmail("user@"))
        assertFalse(PasswordHasher.validateEmail("user@example"))
        assertFalse(PasswordHasher.validateEmail(""))
    }
}

// MARK: - Authentication State Tests

class AuthenticationStateTest {
    
    @Test
    fun testAuthenticationStateUnauthenticated() {
        val state: AuthenticationState = AuthenticationState.Unauthenticated
        assertFalse(state.isAuthenticated)
        assertNull(state.user)
    }
    
    @Test
    fun testAuthenticationStateAuthenticated() {
        val user = UserAccount(email = "test@test.com", passwordHash = "hash")
        val state: AuthenticationState = AuthenticationState.Authenticated(user)
        
        assertTrue(state.isAuthenticated)
        assertNotNull(state.user)
        assertEquals("test@test.com", state.user?.email)
    }
    
    @Test
    fun testAuthenticationStateError() {
        val state: AuthenticationState = AuthenticationState.Error("Something went wrong")
        assertFalse(state.isAuthenticated)
        assertNull(state.user)
    }
    
    @Test
    fun testCloudFeatureAvailability() {
        assertTrue(CloudFeatureAvailability.Available.isAvailable)
        assertFalse(CloudFeatureAvailability.RequiresAuthentication.isAvailable)
        assertFalse(CloudFeatureAvailability.Unavailable("test").isAvailable)
    }
}