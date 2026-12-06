import Foundation
import Combine

// MARK: - Authentication Service Protocol

/// Abstract interface for authentication (required for cloud features)
protocol AuthenticationServiceProtocol {
    /// Create a new account with email and password
    func createAccount(email: String, password: String, displayName: String?) async throws -> UserAccount
    
    /// Log in with email and password
    func login(email: String, password: String) async throws -> Session
    
    /// Log out the current user
    func logout() async throws
    
    /// Get the current authentication state
    var authState: AnyPublisher<AuthenticationState, Never> { get }
    
    /// Get the current session (if authenticated)
    var currentSession: Session? { get }
    
    /// Refresh the current session token
    func refreshSession() async throws -> Session
    
    /// Check if user is authenticated
    var isAuthenticated: Bool { get }
    
    /// Get account for a specific user ID
    func getAccount(id: UUID) async throws -> UserAccount?
}

// MARK: - Local Authentication Service Implementation

/// Local authentication service for offline-first operation
/// Stores accounts in UserDefaults with password hashing
final class LocalAuthenticationService: AuthenticationServiceProtocol, ObservableObject {
    private let userDefaults: UserDefaults
    private let accountsKey = "com.esctuner.accounts"
    private let sessionKey = "com.esctuner.session"
    
    private let authStateSubject = CurrentValueSubject<AuthenticationState, Never>(.unauthenticated)
    var authState: AnyPublisher<AuthenticationState, Never> {
        authStateSubject.eraseToAnyPublisher()
    }
    
    private(set) var currentSession: Session?
    
    var isAuthenticated: Bool {
        return currentSession != nil && !(currentSession?.isExpired ?? true)
    }
    
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        
        // Restore session on init
        restoreSession()
    }
    
    // MARK: - Account Creation
    
    func createAccount(email: String, password: String, displayName: String?) async throws -> UserAccount {
        // Validate inputs
        guard PasswordHasher.validateEmail(email) else {
            throw AuthenticationError.invalidEmail
        }
        
        guard PasswordHasher.validateStrength(password) else {
            throw AuthenticationError.weakPassword
        }
        
        // Check if account already exists
        var accounts = try loadAccounts()
        guard !accounts.contains(where: { $0.email.lowercased() == email.lowercased() }) else {
            throw AuthenticationError.emailAlreadyExists
        }
        
        // Create new account
        let account = UserAccount(
            email: email.lowercased(),
            passwordHash: PasswordHasher.hash(password),
            displayName: displayName ?? ""
        )
        
        accounts.append(account)
        try saveAccounts(accounts)
        
        // Automatically log in after account creation
        let session = try await login(email: email, password: password)
        
        return account
    }
    
    // MARK: - Login
    
    func login(email: String, password: String) async throws -> Session {
        let accounts = try loadAccounts()
        
        guard let account = accounts.first(where: { $0.email.lowercased() == email.lowercased() }) else {
            throw AuthenticationError.invalidCredentials
        }
        
        guard PasswordHasher.verify(password, againstHash: account.passwordHash) else {
            throw AuthenticationError.invalidCredentials
        }
        
        // Create session (30 day expiry for demo)
        let session = Session(
            userId: account.id,
            email: account.email,
            accessToken: generateToken(),
            refreshToken: generateToken(),
            expiresAt: Date().addingTimeInterval(30 * 24 * 60 * 60) // 30 days
        )
        
        currentSession = session
        saveSession(session)
        authStateSubject.send(.authenticated(account))
        
        return session
    }
    
    // MARK: - Logout
    
    func logout() async throws {
        currentSession = nil
        userDefaults.removeObject(forKey: sessionKey)
        authStateSubject.send(.unauthenticated)
    }
    
    // MARK: - Session Refresh
    
    func refreshSession() async throws -> Session {
        guard let session = currentSession else {
            throw AuthenticationError.sessionExpired
        }
        
        guard !session.isExpired else {
            throw AuthenticationError.sessionExpired
        }
        
        // Create new session with refreshed tokens
        let newSession = Session(
            userId: session.userId,
            email: session.email,
            accessToken: generateToken(),
            refreshToken: generateToken(),
            expiresAt: Date().addingTimeInterval(30 * 24 * 60 * 60)
        )
        
        currentSession = newSession
        saveSession(newSession)
        
        return newSession
    }
    
    // MARK: - Account Lookup
    
    func getAccount(id: UUID) async throws -> UserAccount? {
        let accounts = try loadAccounts()
        return accounts.first { $0.id == id }
    }
    
    // MARK: - Private Helpers
    
    private func loadAccounts() throws -> [UserAccount] {
        guard let data = userDefaults.data(forKey: accountsKey) else {
            return []
        }
        return try decoder.decode([UserAccount].self, from: data)
    }
    
    private func saveAccounts(_ accounts: [UserAccount]) throws {
        let data = try encoder.encode(accounts)
        userDefaults.set(data, forKey: accountsKey)
    }
    
    private func saveSession(_ session: Session) {
        guard let data = try? encoder.encode(session) else { return }
        userDefaults.set(data, forKey: sessionKey)
    }
    
    private func restoreSession() {
        guard let data = userDefaults.data(forKey: sessionKey),
              let session = try? decoder.decode(Session.self, from: data) else {
            return
        }
        
        if session.isExpired {
            // Session expired, clear it
            userDefaults.removeObject(forKey: sessionKey)
            authStateSubject.send(.unauthenticated)
            return
        }
        
        currentSession = session
        
        // Restore auth state
        Task {
            do {
                if let account = try await getAccount(id: session.userId) {
                    authStateSubject.send(.authenticated(account))
                } else {
                    // Account no longer exists
                    userDefaults.removeObject(forKey: sessionKey)
                    currentSession = nil
                    authStateSubject.send(.unauthenticated)
                }
            } catch {
                authStateSubject.send(.error(error.localizedDescription))
            }
        }
    }
    
    private func generateToken() -> String {
        return UUID().uuidString + "-" + UUID().uuidString
    }
}

// MARK: - Mock Authentication Service for Testing

/// Mock authentication service for testing without a real backend
final class MockAuthenticationService: AuthenticationServiceProtocol {
    private let authStateSubject = CurrentValueSubject<AuthenticationState, Never>(.unauthenticated)
    var authState: AnyPublisher<AuthenticationState, Never> {
        authStateSubject.eraseToAnyPublisher()
    }
    
    private(set) var currentSession: Session?
    
    var isAuthenticated: Bool {
        return currentSession != nil && !(currentSession?.isExpired ?? true)
    }
    
    private var mockAccounts: [UserAccount] = []
    
    init() {
        // Pre-populate with a test account
        let testAccount = UserAccount(
            email: "test@esctuner.com",
            passwordHash: PasswordHasher.hash("password123"),
            displayName: "Test User"
        )
        mockAccounts.append(testAccount)
    }
    
    func createAccount(email: String, password: String, displayName: String?) async throws -> UserAccount {
        guard PasswordHasher.validateEmail(email) else {
            throw AuthenticationError.invalidEmail
        }
        
        guard PasswordHasher.validateStrength(password) else {
            throw AuthenticationError.weakPassword
        }
        
        guard !mockAccounts.contains(where: { $0.email.lowercased() == email.lowercased() }) else {
            throw AuthenticationError.emailAlreadyExists
        }
        
        let account = UserAccount(
            email: email.lowercased(),
            passwordHash: PasswordHasher.hash(password),
            displayName: displayName ?? ""
        )
        
        mockAccounts.append(account)
        
        // Auto-login
        let session = Session(
            userId: account.id,
            email: account.email,
            accessToken: "mock-token",
            refreshToken: "mock-refresh",
            expiresAt: Date().addingTimeInterval(30 * 24 * 60 * 60)
        )
        
        currentSession = session
        authStateSubject.send(.authenticated(account))
        
        return account
    }
    
    func login(email: String, password: String) async throws -> Session {
        guard let account = mockAccounts.first(where: { $0.email.lowercased() == email.lowercased() }) else {
            throw AuthenticationError.invalidCredentials
        }
        
        guard PasswordHasher.verify(password, againstHash: account.passwordHash) else {
            throw AuthenticationError.invalidCredentials
        }
        
        let session = Session(
            userId: account.id,
            email: account.email,
            accessToken: "mock-token",
            refreshToken: "mock-refresh",
            expiresAt: Date().addingTimeInterval(30 * 24 * 60 * 60)
        )
        
        currentSession = session
        authStateSubject.send(.authenticated(account))
        
        return session
    }
    
    func logout() async throws {
        currentSession = nil
        authStateSubject.send(.unauthenticated)
    }
    
    func refreshSession() async throws -> Session {
        guard let session = currentSession else {
            throw AuthenticationError.sessionExpired
        }
        
        let newSession = Session(
            userId: session.userId,
            email: session.email,
            accessToken: "mock-token-refreshed",
            refreshToken: "mock-refresh-refreshed",
            expiresAt: Date().addingTimeInterval(30 * 24 * 60 * 60)
        )
        
        currentSession = newSession
        return newSession
    }
    
    func getAccount(id: UUID) async throws -> UserAccount? {
        return mockAccounts.first { $0.id == id }
    }
}

// MARK: - Cloud Feature Availability

/// Extension to check cloud feature availability based on auth state
extension AuthenticationServiceProtocol {
    func checkCloudFeatureAvailability() -> CloudFeatureAvailability {
        if isAuthenticated {
            return .available
        } else {
            return .requiresAuthentication
        }
    }
}