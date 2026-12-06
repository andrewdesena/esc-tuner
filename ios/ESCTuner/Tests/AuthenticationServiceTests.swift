import XCTest
@testable import ESCTuner

/// Tests for the Authentication System (Task #9)
///
/// These tests cover:
/// - Account creation with validation
/// - Login/logout flow
/// - Session management and expiry
/// - Password hashing and validation
/// - Email validation
/// - Anonymous/local-only mode
final class AuthenticationServiceTests: XCTestCase {
    
    var mockService: MockAuthenticationService!
    var localService: LocalAuthenticationService!
    var testUserDefaults: UserDefaults!
    
    override func setUp() async throws {
        mockService = MockAuthenticationService()
        
        // Use a dedicated test UserDefaults suite to avoid polluting real storage
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.\(UUID().uuidString)")!
        localService = LocalAuthenticationService(userDefaults: testUserDefaults)
    }
    
    override func tearDown() async throws {
        mockService = nil
        localService = nil
        testUserDefaults = nil
    }
    
    // MARK: - Account Creation Tests
    
    func testCreateAccount() async throws {
        let account = try await mockService.createAccount(
            email: "newuser@test.com",
            password: "securepassword123",
            displayName: "New User"
        )
        
        XCTAssertEqual(account.email, "newuser@test.com")
        XCTAssertEqual(account.displayName, "New User")
        XCTAssertFalse(account.passwordHash.isEmpty)
        
        // Should be auto-logged in
        XCTAssertTrue(mockService.isAuthenticated)
        XCTAssertNotNil(mockService.currentSession)
    }
    
    func testCreateAccountInvalidEmail() async throws {
        do {
            _ = try await mockService.createAccount(
                email: "not-an-email",
                password: "securepassword123",
                displayName: nil
            )
            XCTFail("Should have thrown invalidEmail error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "Please enter a valid email address")
        }
    }
    
    func testCreateAccountWeakPassword() async throws {
        do {
            _ = try await mockService.createAccount(
                email: "test@test.com",
                password: "short",
                displayName: nil
            )
            XCTFail("Should have thrown weakPassword error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "Password must be at least 8 characters")
        }
    }
    
    func testCreateAccountDuplicateEmail() async throws {
        // Create first account
        _ = try await mockService.createAccount(
            email: "duplicate@test.com",
            password: "password123",
            displayName: nil
        )
        
        // Try to create duplicate
        do {
            _ = try await mockService.createAccount(
                email: "duplicate@test.com",
                password: "password456",
                displayName: nil
            )
            XCTFail("Should have thrown emailAlreadyExists error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "An account with this email already exists")
        }
    }
    
    func testCreateAccountCaseInsensitiveEmail() async throws {
        // Create account with lowercase email
        _ = try await mockService.createAccount(
            email: "case@test.com",
            password: "password123",
            displayName: nil
        )
        
        // Try to create with uppercase - should fail (case-insensitive check)
        do {
            _ = try await mockService.createAccount(
                email: "CASE@TEST.COM",
                password: "password456",
                displayName: nil
            )
            XCTFail("Should have thrown emailAlreadyExists error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "An account with this email already exists")
        }
    }
    
    // MARK: - Login Tests
    
    func testLoginWithExistingAccount() async throws {
        // Create account first
        _ = try await mockService.createAccount(
            email: "login@test.com",
            password: "password123",
            displayName: "Login User"
        )
        
        // Log out
        try await mockService.logout()
        XCTAssertFalse(mockService.isAuthenticated)
        
        // Log back in
        let session = try await mockService.login(email: "login@test.com", password: "password123")
        
        XCTAssertTrue(mockService.isAuthenticated)
        XCTAssertEqual(session.email, "login@test.com")
        XCTAssertFalse(session.isExpired)
    }
    
    func testLoginInvalidCredentials() async throws {
        do {
            _ = try await mockService.login(email: "nonexistent@test.com", password: "wrongpassword")
            XCTFail("Should have thrown invalidCredentials error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "Invalid email or password")
        }
    }
    
    func testLoginWrongPassword() async throws {
        // Create account
        _ = try await mockService.createAccount(
            email: "wrongpw@test.com",
            password: "correctpassword",
            displayName: nil
        )
        
        // Log out
        try await mockService.logout()
        
        // Try wrong password
        do {
            _ = try await mockService.login(email: "wrongpw@test.com", password: "wrongpassword")
            XCTFail("Should have thrown invalidCredentials error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "Invalid email or password")
        }
    }
    
    func testLoginEmailCaseInsensitive() async throws {
        // Create account
        _ = try await mockService.createAccount(
            email: "casing@test.com",
            password: "password123",
            displayName: nil
        )
        
        // Log out
        try await mockService.logout()
        
        // Login with different case
        let session = try await mockService.login(email: "CASING@TEST.COM", password: "password123")
        
        XCTAssertTrue(mockService.isAuthenticated)
        XCTAssertEqual(session.email, "casing@test.com") // Should be normalized to lowercase
    }
    
    // MARK: - Logout Tests
    
    func testLogout() async throws {
        // Create and login
        _ = try await mockService.createAccount(
            email: "logout@test.com",
            password: "password123",
            displayName: nil
        )
        
        XCTAssertTrue(mockService.isAuthenticated)
        
        // Logout
        try await mockService.logout()
        
        XCTAssertFalse(mockService.isAuthenticated)
        XCTAssertNil(mockService.currentSession)
    }
    
    func testLogoutWhenNotAuthenticated() async throws {
        // Should not throw when already logged out
        try await mockService.logout()
        XCTAssertFalse(mockService.isAuthenticated)
    }
    
    // MARK: - Session Management Tests
    
    func testSessionExpiry() async throws {
        // Create account with short expiry for testing
        let session = Session(
            userId: UUID(),
            email: "expired@test.com",
            accessToken: "token",
            refreshToken: "refresh",
            expiresAt: Date().addingTimeInterval(-60) // Expired 1 minute ago
        )
        
        XCTAssertTrue(session.isExpired)
    }
    
    func testSessionNeedsRefresh() async throws {
        // Session expiring in 3 minutes should need refresh
        let session = Session(
            userId: UUID(),
            email: "refresh@test.com",
            accessToken: "token",
            refreshToken: "refresh",
            expiresAt: Date().addingTimeInterval(3 * 60) // 3 minutes from now
        )
        
        XCTAssertTrue(session.needsRefresh)
        XCTAssertFalse(session.isExpired)
    }
    
    func testSessionDoesNotNeedRefresh() async throws {
        // Session expiring in 1 hour should not need refresh
        let session = Session(
            userId: UUID(),
            email: "fresh@test.com",
            accessToken: "token",
            refreshToken: "refresh",
            expiresAt: Date().addingTimeInterval(60 * 60) // 1 hour from now
        )
        
        XCTAssertFalse(session.needsRefresh)
        XCTAssertFalse(session.isExpired)
    }
    
    func testRefreshSession() async throws {
        // Create account
        _ = try await mockService.createAccount(
            email: "refresh@test.com",
            password: "password123",
            displayName: nil
        )
        
        // Refresh session
        let newSession = try await mockService.refreshSession()
        
        XCTAssertTrue(mockService.isAuthenticated)
        XCTAssertEqual(newSession.email, "refresh@test.com")
        XCTAssertFalse(newSession.isExpired)
    }
    
    func testRefreshSessionWhenNotAuthenticated() async throws {
        do {
            _ = try await mockService.refreshSession()
            XCTFail("Should have thrown sessionExpired error")
        } catch let error as AuthenticationError {
            XCTAssertEqual(error.localizedDescription, "Your session has expired. Please log in again.")
        }
    }
    
    // MARK: - Account Lookup Tests
    
    func testGetAccountById() async throws {
        let createdAccount = try await mockService.createAccount(
            email: "lookup@test.com",
            password: "password123",
            displayName: "Lookup User"
        )
        
        let fetchedAccount = try await mockService.getAccount(id: createdAccount.id)
        
        XCTAssertNotNil(fetchedAccount)
        XCTAssertEqual(fetchedAccount?.email, "lookup@test.com")
        XCTAssertEqual(fetchedAccount?.displayName, "Lookup User")
    }
    
    func testGetAccountByIdNotFound() async throws {
        let account = try await mockService.getAccount(id: UUID())
        XCTAssertNil(account)
    }
    
    // MARK: - Pre-populated Test Account Tests
    
    func testPrepopulatedTestAccount() async throws {
        // Mock service comes with a pre-populated test account
        let session = try await mockService.login(email: "test@esctuner.com", password: "password123")
        
        XCTAssertTrue(mockService.isAuthenticated)
        XCTAssertEqual(session.email, "test@esctuner.com")
    }
    
    // MARK: - Cloud Feature Availability Tests
    
    func testCloudFeatureAvailabilityWhenAuthenticated() async throws {
        _ = try await mockService.createAccount(
            email: "cloud@test.com",
            password: "password123",
            displayName: nil
        )
        
        let availability = mockService.checkCloudFeatureAvailability()
        XCTAssertTrue(availability.isAvailable)
    }
    
    func testCloudFeatureAvailabilityWhenNotAuthenticated() async throws {
        try await mockService.logout()
        
        let availability = mockService.checkCloudFeatureAvailability()
        XCTAssertFalse(availability.isAvailable)
    }
    
    // MARK: - Local Service Persistence Tests
    
    func testLocalServiceCreateAndLogin() async throws {
        // Create account via local service
        let account = try await localService.createAccount(
            email: "local@test.com",
            password: "password123",
            displayName: "Local User"
        )
        
        XCTAssertEqual(account.email, "local@test.com")
        XCTAssertTrue(localService.isAuthenticated)
        
        // Logout
        try await localService.logout()
        XCTAssertFalse(localService.isAuthenticated)
        
        // Login again
        let session = try await localService.login(email: "local@test.com", password: "password123")
        
        XCTAssertTrue(localService.isAuthenticated)
        XCTAssertEqual(session.email, "local@test.com")
    }
    
    func testLocalServiceSessionPersists() async throws {
        // Create and login
        _ = try await localService.createAccount(
            email: "persist@test.com",
            password: "password123",
            displayName: nil
        )
        
        let originalSession = localService.currentSession
        
        // Create a new service instance (simulating app restart)
        let newService = LocalAuthenticationService(userDefaults: testUserDefaults)
        
        // Session should be restored
        XCTAssertNotNil(newService.currentSession)
        XCTAssertEqual(newService.currentSession?.email, originalSession?.email)
    }
    
    func testLocalServiceExpiredSessionCleared() async throws {
        // Manually save an expired session
        let expiredSession = Session(
            userId: UUID(),
            email: "expired@test.com",
            accessToken: "token",
            refreshToken: "refresh",
            expiresAt: Date().addingTimeInterval(-3600) // Expired 1 hour ago
        )
        
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(expiredSession)
        testUserDefaults.set(data, forKey: "com.esctuner.session")
        
        // Create service - should clear expired session
        let newService = LocalAuthenticationService(userDefaults: testUserDefaults)
        
        // Give async task time to run
        try await Task.sleep(nanoseconds: 100_000_000)
        
        XCTAssertNil(newService.currentSession)
        XCTAssertFalse(newService.isAuthenticated)
    }
}

// MARK: - Password Hasher Tests

final class PasswordHasherTests: XCTestCase {
    
    func testPasswordHashing() {
        let password = "mySecurePassword123"
        let hash = PasswordHasher.hash(password)
        
        XCTAssertFalse(hash.isEmpty)
        XCTAssertNotEqual(hash, password)
        
        // Same password should produce same hash
        let hash2 = PasswordHasher.hash(password)
        XCTAssertEqual(hash, hash2)
    }
    
    func testPasswordVerification() {
        let password = "testPassword123"
        let hash = PasswordHasher.hash(password)
        
        XCTAssertTrue(PasswordHasher.verify(password, againstHash: hash))
        XCTAssertFalse(PasswordHasher.verify("wrongPassword", againstHash: hash))
    }
    
    func testPasswordStrengthValidation() {
        // Valid passwords (8+ chars)
        XCTAssertTrue(PasswordHasher.validateStrength("password123"))
        XCTAssertTrue(PasswordHasher.validateStrength("12345678"))
        XCTAssertTrue(PasswordHasher.validateStrength("aB3$eFgH"))
        
        // Invalid passwords (< 8 chars)
        XCTAssertFalse(PasswordHasher.validateStrength("short"))
        XCTAssertFalse(PasswordHasher.validateStrength("1234567"))
        XCTAssertFalse(PasswordHasher.validateStrength(""))
    }
    
    func testEmailValidation() {
        // Valid emails
        XCTAssertTrue(PasswordHasher.validateEmail("user@example.com"))
        XCTAssertTrue(PasswordHasher.validateEmail("user.name@domain.co.uk"))
        XCTAssertTrue(PasswordHasher.validateEmail("user+tag@example.com"))
        
        // Invalid emails
        XCTAssertFalse(PasswordHasher.validateEmail("not-an-email"))
        XCTAssertFalse(PasswordHasher.validateEmail("@example.com"))
        XCTAssertFalse(PasswordHasher.validateEmail("user@"))
        XCTAssertFalse(PasswordHasher.validateEmail("user@example"))
        XCTAssertFalse(PasswordHasher.validateEmail(""))
    }
}

// MARK: - Authentication State Tests

final class AuthenticationStateTests: XCTestCase {
    
    func testAuthenticationStateUnauthenticated() {
        let state = AuthenticationState.unauthenticated
        XCTAssertFalse(state.isAuthenticated)
        XCTAssertNil(state.user)
    }
    
    func testAuthenticationStateAuthenticated() {
        let user = UserAccount(email: "test@test.com", passwordHash: "hash")
        let state = AuthenticationState.authenticated(user)
        
        XCTAssertTrue(state.isAuthenticated)
        XCTAssertNotNil(state.user)
        XCTAssertEqual(state.user?.email, "test@test.com")
    }
    
    func testAuthenticationStateError() {
        let state = AuthenticationState.error("Something went wrong")
        XCTAssertFalse(state.isAuthenticated)
        XCTAssertNil(state.user)
    }
    
    func testCloudFeatureAvailability() {
        XCTAssertTrue(CloudFeatureAvailability.available.isAvailable)
        XCTAssertFalse(CloudFeatureAvailability.requiresAuthentication.isAvailable)
        XCTAssertFalse(CloudFeatureAvailability.unavailable("test").isAvailable)
    }
}