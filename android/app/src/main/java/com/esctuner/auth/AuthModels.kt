package com.esctuner.auth

import java.security.MessageDigest
import java.util.Base64
import java.util.UUID

/**
 * User account with email and password authentication
 * Required for cloud features (sync, tune library)
 */
data class UserAccount(
    val id: String = UUID.randomUUID().toString(),
    val email: String,
    val passwordHash: String,
    val displayName: String = "",
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
) {
    init {
        require(email.isNotBlank()) { "Email cannot be blank" }
    }
    
    /**
     * Get display name, falling back to email if not set
     */
    fun getDisplayName(): String {
        return displayName.ifBlank { email }
    }
}

/**
 * Session representing an authenticated user
 */
data class Session(
    val userId: String,
    val email: String,
    val accessToken: String,
    val refreshToken: String,
    val expiresAt: Long,
    val createdAt: Long = System.currentTimeMillis()
) {
    /**
     * Check if session is expired
     */
    fun isExpired(): Boolean {
        return System.currentTimeMillis() > expiresAt
    }
    
    /**
     * Check if session needs refresh (within 5 minutes of expiry)
     */
    fun needsRefresh(): Boolean {
        val refreshThreshold = 5 * 60 * 1000L // 5 minutes in milliseconds
        return System.currentTimeMillis() + refreshThreshold > expiresAt
    }
}

/**
 * Authentication state for the app
 */
sealed class AuthenticationState {
    object Unauthenticated : AuthenticationState()
    object Authenticating : AuthenticationState()
    data class Authenticated(val user: UserAccount) : AuthenticationState()
    data class Error(val message: String) : AuthenticationState()
    
    val isAuthenticated: Boolean
        get() = this is Authenticated
    
    val user: UserAccount?
        get() = (this as? Authenticated)?.user
}

/**
 * Cloud feature availability based on authentication
 */
sealed class CloudFeatureAvailability {
    object Available : CloudFeatureAvailability()
    object RequiresAuthentication : CloudFeatureAvailability()
    data class Unavailable(val reason: String) : CloudFeatureAvailability()
    
    val isAvailable: Boolean
        get() = this is Available
}

/**
 * Authentication errors
 */
sealed class AuthenticationError(message: String) : Exception(message) {
    class InvalidEmail : AuthenticationError("Please enter a valid email address")
    class WeakPassword : AuthenticationError("Password must be at least 8 characters")
    class EmailAlreadyExists : AuthenticationError("An account with this email already exists")
    class InvalidCredentials : AuthenticationError("Invalid email or password")
    class AccountNotFound : AuthenticationError("Account not found")
    class NetworkError(message: String) : AuthenticationError("Network error: $message")
    class SessionExpired : AuthenticationError("Your session has expired. Please log in again.")
    class TokenRefreshFailed : AuthenticationError("Failed to refresh authentication token")
}

/**
 * Password hashing utility
 * 
 * Note: In production, use bcrypt or Argon2 with salt.
 * This implementation uses SHA-256 for demo purposes only.
 */
object PasswordHasher {
    /**
     * Hash a password using SHA-256
     */
    fun hash(password: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val hashBytes = digest.digest(password.toByteArray(Charsets.UTF_8))
        return Base64.getEncoder().encodeToString(hashBytes)
    }
    
    /**
     * Verify a password against a hash
     */
    fun verify(password: String, hash: String): Boolean {
        return hash(password) == hash
    }
    
    /**
     * Validate password strength (minimum 8 characters)
     */
    fun validateStrength(password: String): Boolean {
        return password.length >= 8
    }
    
    /**
     * Validate email format
     */
    fun validateEmail(email: String): Boolean {
        val emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Z|a-z]{2,}$".toRegex()
        return email.matches(emailRegex)
    }
}