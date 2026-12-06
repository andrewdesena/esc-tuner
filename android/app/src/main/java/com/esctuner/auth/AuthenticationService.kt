package com.esctuner.auth

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject

/**
 * Abstract interface for authentication service
 * Required for cloud features (sync, tune library)
 */
interface AuthenticationService {
    /**
     * Create a new account with email and password
     */
    suspend fun createAccount(email: String, password: String, displayName: String?): UserAccount
    
    /**
     * Log in with email and password
     */
    suspend fun login(email: String, password: String): Session
    
    /**
     * Log out the current user
     */
    suspend fun logout()
    
    /**
     * Get the current authentication state
     */
    val authState: StateFlow<AuthenticationState>
    
    /**
     * Get the current session (if authenticated)
     */
    val currentSession: Session?
    
    /**
     * Refresh the current session token
     */
    suspend fun refreshSession(): Session
    
    /**
     * Check if user is authenticated
     */
    val isAuthenticated: Boolean
    
    /**
     * Get account for a specific user ID
     */
    suspend fun getAccount(id: String): UserAccount?
    
    /**
     * Check cloud feature availability
     */
    fun checkCloudFeatureAvailability(): CloudFeatureAvailability
}

/**
 * Local authentication service implementation
 * Stores accounts in SharedPreferences with password hashing
 * 
 * For offline-first operation: accounts are stored locally.
 * In production, this would sync with a backend service.
 */
class LocalAuthenticationService(
    private val prefs: android.content.SharedPreferences
) : AuthenticationService {
    
    companion object {
        private const val KEY_ACCOUNTS = "auth_accounts"
        private const val KEY_SESSION = "auth_session"
    }
    
    private val _authState = MutableStateFlow<AuthenticationState>(AuthenticationState.Unauthenticated)
    override val authState: StateFlow<AuthenticationState> = _authState.asStateFlow()
    
    override var currentSession: Session? = null
        private set
    
    override val isAuthenticated: Boolean
        get() = currentSession != null && !(currentSession?.isExpired() ?: true)
    
    init {
        // Restore session on init
        restoreSession()
    }
    
    override suspend fun createAccount(email: String, password: String, displayName: String?): UserAccount {
        // Validate inputs
        if (!PasswordHasher.validateEmail(email)) {
            throw AuthenticationError.InvalidEmail()
        }
        
        if (!PasswordHasher.validateStrength(password)) {
            throw AuthenticationError.WeakPassword()
        }
        
        // Check if account already exists (case-insensitive)
        val accounts = loadAccounts()
        if (accounts.any { it.email.lowercase() == email.lowercase() }) {
            throw AuthenticationError.EmailAlreadyExists()
        }
        
        // Create new account
        val account = UserAccount(
            email = email.lowercase(),
            passwordHash = PasswordHasher.hash(password),
            displayName = displayName ?: ""
        )
        
        val updatedAccounts = accounts.toMutableList()
        updatedAccounts.add(account)
        saveAccounts(updatedAccounts)
        
        // Automatically log in after account creation
        login(email, password)
        
        return account
    }
    
    override suspend fun login(email: String, password: String): Session {
        val accounts = loadAccounts()
        
        val account = accounts.find { it.email.lowercase() == email.lowercase() }
            ?: throw AuthenticationError.InvalidCredentials()
        
        if (!PasswordHasher.verify(password, account.passwordHash)) {
            throw AuthenticationError.InvalidCredentials()
        }
        
        // Create session (30 day expiry)
        val session = Session(
            userId = account.id,
            email = account.email,
            accessToken = generateToken(),
            refreshToken = generateToken(),
            expiresAt = System.currentTimeMillis() + (30L * 24 * 60 * 60 * 1000) // 30 days
        )
        
        currentSession = session
        saveSession(session)
        _authState.value = AuthenticationState.Authenticated(account)
        
        return session
    }
    
    override suspend fun logout() {
        currentSession = null
        prefs.edit().remove(KEY_SESSION).apply()
        _authState.value = AuthenticationState.Unauthenticated
    }
    
    override suspend fun refreshSession(): Session {
        val session = currentSession ?: throw AuthenticationError.SessionExpired()
        
        if (session.isExpired()) {
            throw AuthenticationError.SessionExpired()
        }
        
        // Create new session with refreshed tokens
        val newSession = Session(
            userId = session.userId,
            email = session.email,
            accessToken = generateToken(),
            refreshToken = generateToken(),
            expiresAt = System.currentTimeMillis() + (30L * 24 * 60 * 60 * 1000)
        )
        
        currentSession = newSession
        saveSession(newSession)
        
        return newSession
    }
    
    override suspend fun getAccount(id: String): UserAccount? {
        val accounts = loadAccounts()
        return accounts.find { it.id == id }
    }
    
    override fun checkCloudFeatureAvailability(): CloudFeatureAvailability {
        return if (isAuthenticated) {
            CloudFeatureAvailability.Available
        } else {
            CloudFeatureAvailability.RequiresAuthentication
        }
    }
    
    // MARK: - Private Helpers
    
    private fun loadAccounts(): List<UserAccount> {
        val jsonString = prefs.getString(KEY_ACCOUNTS, "[]") ?: "[]"
        
        return try {
            val jsonArray = JSONArray(jsonString)
            (0 until jsonArray.length()).map { i ->
                val obj = jsonArray.getJSONObject(i)
                UserAccount(
                    id = obj.getString("id"),
                    email = obj.getString("email"),
                    passwordHash = obj.getString("passwordHash"),
                    displayName = obj.optString("displayName", ""),
                    createdAt = obj.optLong("createdAt", System.currentTimeMillis()),
                    updatedAt = obj.optLong("updatedAt", System.currentTimeMillis())
                )
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    private fun saveAccounts(accounts: List<UserAccount>) {
        val jsonArray = JSONArray()
        
        accounts.forEach { account ->
            val obj = JSONObject()
            obj.put("id", account.id)
            obj.put("email", account.email)
            obj.put("passwordHash", account.passwordHash)
            obj.put("displayName", account.displayName)
            obj.put("createdAt", account.createdAt)
            obj.put("updatedAt", account.updatedAt)
            jsonArray.put(obj)
        }
        
        prefs.edit().putString(KEY_ACCOUNTS, jsonArray.toString()).apply()
    }
    
    private fun saveSession(session: Session) {
        val obj = JSONObject()
        obj.put("userId", session.userId)
        obj.put("email", session.email)
        obj.put("accessToken", session.accessToken)
        obj.put("refreshToken", session.refreshToken)
        obj.put("expiresAt", session.expiresAt)
        obj.put("createdAt", session.createdAt)
        
        prefs.edit().putString(KEY_SESSION, obj.toString()).apply()
    }
    
    private fun restoreSession() {
        val jsonString = prefs.getString(KEY_SESSION, null) ?: return
        
        try {
            val obj = JSONObject(jsonString)
            val session = Session(
                userId = obj.getString("userId"),
                email = obj.getString("email"),
                accessToken = obj.getString("accessToken"),
                refreshToken = obj.getString("refreshToken"),
                expiresAt = obj.getLong("expiresAt"),
                createdAt = obj.optLong("createdAt", System.currentTimeMillis())
            )
            
            if (session.isExpired()) {
                // Session expired, clear it
                prefs.edit().remove(KEY_SESSION).apply()
                _authState.value = AuthenticationState.Unauthenticated
                return
            }
            
            currentSession = session
            
            // Restore auth state
            val accounts = loadAccounts()
            val account = accounts.find { it.id == session.userId }
            
            if (account != null) {
                _authState.value = AuthenticationState.Authenticated(account)
            } else {
                // Account no longer exists
                prefs.edit().remove(KEY_SESSION).apply()
                currentSession = null
                _authState.value = AuthenticationState.Unauthenticated
            }
        } catch (e: Exception) {
            // Invalid session data, clear it
            prefs.edit().remove(KEY_SESSION).apply()
            _authState.value = AuthenticationState.Unauthenticated
        }
    }
    
    private fun generateToken(): String {
        return "${UUID.randomUUID()}-${UUID.randomUUID()}"
    }
}

// Helper function for safe JSON long parsing
private fun JSONObject.optLong(key: String, default: Long): Long {
    return try {
        if (has(key) && !isNull(key)) getLong(key) else default
    } catch (e: Exception) {
        default
    }
}

/**
 * Mock authentication service for testing
 */
class MockAuthenticationService : AuthenticationService {
    
    private val _authState = MutableStateFlow<AuthenticationState>(AuthenticationState.Unauthenticated)
    override val authState: StateFlow<AuthenticationState> = _authState.asStateFlow()
    
    override var currentSession: Session? = null
        private set
    
    override val isAuthenticated: Boolean
        get() = currentSession != null && !(currentSession?.isExpired() ?: true)
    
    private val mockAccounts = mutableListOf<UserAccount>()
    
    init {
        // Pre-populate with a test account
        mockAccounts.add(
            UserAccount(
                email = "test@esctuner.com",
                passwordHash = PasswordHasher.hash("password123"),
                displayName = "Test User"
            )
        )
    }
    
    override suspend fun createAccount(email: String, password: String, displayName: String?): UserAccount {
        if (!PasswordHasher.validateEmail(email)) {
            throw AuthenticationError.InvalidEmail()
        }
        
        if (!PasswordHasher.validateStrength(password)) {
            throw AuthenticationError.WeakPassword()
        }
        
        if (mockAccounts.any { it.email.lowercase() == email.lowercase() }) {
            throw AuthenticationError.EmailAlreadyExists()
        }
        
        val account = UserAccount(
            email = email.lowercase(),
            passwordHash = PasswordHasher.hash(password),
            displayName = displayName ?: ""
        )
        
        mockAccounts.add(account)
        
        // Auto-login
        val session = Session(
            userId = account.id,
            email = account.email,
            accessToken = "mock-token",
            refreshToken = "mock-refresh",
            expiresAt = System.currentTimeMillis() + (30L * 24 * 60 * 60 * 1000)
        )
        
        currentSession = session
        _authState.value = AuthenticationState.Authenticated(account)
        
        return account
    }
    
    override suspend fun login(email: String, password: String): Session {
        val account = mockAccounts.find { it.email.lowercase() == email.lowercase() }
            ?: throw AuthenticationError.InvalidCredentials()
        
        if (!PasswordHasher.verify(password, account.passwordHash)) {
            throw AuthenticationError.InvalidCredentials()
        }
        
        val session = Session(
            userId = account.id,
            email = account.email,
            accessToken = "mock-token",
            refreshToken = "mock-refresh",
            expiresAt = System.currentTimeMillis() + (30L * 24 * 60 * 60 * 1000)
        )
        
        currentSession = session
        _authState.value = AuthenticationState.Authenticated(account)
        
        return session
    }
    
    override suspend fun logout() {
        currentSession = null
        _authState.value = AuthenticationState.Unauthenticated
    }
    
    override suspend fun refreshSession(): Session {
        val session = currentSession ?: throw AuthenticationError.SessionExpired()
        
        val newSession = Session(
            userId = session.userId,
            email = session.email,
            accessToken = "mock-token-refreshed",
            refreshToken = "mock-refresh-refreshed",
            expiresAt = System.currentTimeMillis() + (30L * 24 * 60 * 60 * 1000)
        )
        
        currentSession = newSession
        return newSession
    }
    
    override suspend fun getAccount(id: String): UserAccount? {
        return mockAccounts.find { it.id == id }
    }
    
    override fun checkCloudFeatureAvailability(): CloudFeatureAvailability {
        return if (isAuthenticated) {
            CloudFeatureAvailability.Available
        } else {
            CloudFeatureAvailability.RequiresAuthentication
        }
    }
}