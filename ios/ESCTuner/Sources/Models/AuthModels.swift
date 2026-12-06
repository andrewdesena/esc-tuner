import Foundation

// MARK: - Authentication Domain Models

/// User account with email and password
struct UserAccount: Codable, Equatable, Identifiable {
    let id: UUID
    var email: String
    var passwordHash: String
    var displayName: String
    var createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        email: String,
        passwordHash: String,
        displayName: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.email = email
        self.passwordHash = passwordHash
        self.displayName = displayName.isEmpty ? email : displayName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Session state representing authenticated user
struct Session: Codable, Equatable {
    let userId: UUID
    let email: String
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
    let createdAt: Date
    
    init(
        userId: UUID,
        email: String,
        accessToken: String,
        refreshToken: String,
        expiresAt: Date,
        createdAt: Date = Date()
    ) {
        self.userId = userId
        self.email = email
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        self.createdAt = createdAt
    }
    
    /// Check if session is expired
    var isExpired: Bool {
        Date() > expiresAt
    }
    
    /// Check if session needs refresh (within 5 minutes of expiry)
    var needsRefresh: Bool {
        let refreshThreshold = TimeInterval(5 * 60) // 5 minutes
        return Date().addingTimeInterval(refreshThreshold) > expiresAt
    }
}

/// Authentication state for the app
enum AuthenticationState: Equatable {
    case unauthenticated
    case authenticating
    case authenticated(UserAccount)
    case error(String)
    
    var isAuthenticated: Bool {
        if case .authenticated = self { return true }
        return false
    }
    
    var user: UserAccount? {
        if case .authenticated(let user) = self { return user }
        return nil
    }
}

/// Cloud feature availability based on authentication
enum CloudFeatureAvailability: Equatable {
    case available
    case requiresAuthentication
    case unavailable(String)
    
    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }
}

// MARK: - Authentication Errors

enum AuthenticationError: Error, LocalizedError {
    case invalidEmail
    case weakPassword
    case emailAlreadyExists
    case invalidCredentials
    case accountNotFound
    case networkError(String)
    case sessionExpired
    case tokenRefreshFailed
    
    var errorDescription: String? {
        switch self {
        case .invalidEmail:
            return "Please enter a valid email address"
        case .weakPassword:
            return "Password must be at least 8 characters"
        case .emailAlreadyExists:
            return "An account with this email already exists"
        case .invalidCredentials:
            return "Invalid email or password"
        case .accountNotFound:
            return "Account not found"
        case .networkError(let message):
            return "Network error: \(message)"
        case .sessionExpired:
            return "Your session has expired. Please log in again."
        case .tokenRefreshFailed:
            return "Failed to refresh authentication token"
        }
    }
}

// MARK: - Password Hashing

/// Simple password hashing utility
/// Note: In production, use a proper hashing algorithm like bcrypt or Argon2
struct PasswordHasher {
    /// Hash a password using SHA256 (simplified for demo)
    static func hash(_ password: String) -> String {
        // In production, use bcrypt/Argon2 with salt
        // For demo purposes, we'll use a simple hash
        let data = Data(password.utf8)
        let hash = data.withUnsafeBytes { (bytes: UnsafePointer<UInt8>) -> [UInt8] in
            var hasher = SHA256()
            hasher.update(data: Data(bytes: bytes, count: data.count))
            return hasher.finalize()
        }
        return Data(hash).base64EncodedString()
    }
    
    /// Verify a password against a hash
    static func verify(_ password: String, againstHash hash: String) -> Bool {
        return hash(password) == hash
    }
    
    /// Validate password strength
    static func validateStrength(_ password: String) -> Bool {
        // Minimum 8 characters
        return password.count >= 8
    }
    
    /// Validate email format
    static func validateEmail(_ email: String) -> Bool {
        let emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Z|a-z]{2,}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return predicate.evaluate(with: email)
    }
}

// MARK: - SHA256 Implementation (for password hashing)

struct SHA256 {
    private var h0: UInt32 = 0x6a09e667
    private var h1: UInt32 = 0xbb67ae85
    private var h2: UInt32 = 0x3c6ef372
    private var h3: UInt32 = 0xa54ff53a
    private var h4: UInt32 = 0x510e527f
    private var h5: UInt32 = 0x9b05688c
    private var h6: UInt32 = 0x1f83d9ab
    private var h7: UInt32 = 0x5be0cd19
    
    private let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
        0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
        0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
        0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
        0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
        0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]
    
    mutating func update(data: Data) {
        var message = [UInt8](data)
        let originalLength = message.count
        
        // Pre-forming: adding padding bits
        message.append(0x80)
        while message.count % 64 != 56 {
            message.append(0x00)
        }
        
        // Append length (as 64-bit big-endian)
        let lengthBytes = withUnsafeBytes(of: UInt64(originalLength).bigEndian) { Data($0) }
        message.append(contentsOf: lengthBytes)
        
        // Process each 512-bit (64-byte) chunk
        var offset = 0
        while offset < message.count {
            processChunk(Data(message[offset..<min(offset + 64, message.count)]))
            offset += 64
        }
    }
    
    mutating func finalize() -> [UInt8] {
        var result = [UInt8]()
        
        // Append hash values (as 32-bit big-endian)
        let values: [UInt32] = [h0, h1, h2, h3, h4, h5, h6, h7]
        for value in values {
            let bytes = withUnsafeBytes(of: value.bigEndian) { Array($0) }
            result.append(contentsOf: bytes)
        }
        
        return result
    }
    
    private mutating func processChunk(_ chunk: Data) {
        var w = [UInt32](repeating: 0, count: 64)
        
        // Create message schedule
        for i in 0..<16 {
            let offset = i * 4
            w[i] = UInt32(chunk[offset]) << 24 |
                   UInt32(chunk[offset + 1]) << 16 |
                   UInt32(chunk[offset + 2]) << 8 |
                   UInt32(chunk[offset + 3])
        }
        
        for i in 16..<64 {
            let s0 = rightRotate(w[i-15], 7) ^ rightRotate(w[i-15], 18) ^ (w[i-15] >> 3)
            let s1 = rightRotate(w[i-2], 17) ^ rightRotate(w[i-2], 19) ^ (w[i-2] >> 10)
            w[i] = w[i-16] &+ s0 &+ w[i-7] &+ s1
        }
        
        // Initialize working variables
        var a = h0
        var b = h1
        var c = h2
        var d = h3
        var e = h4
        var f = h5
        var g = h6
        var h = h7
        
        // Main loop
        for i in 0..<64 {
            let s1 = rightRotate(e, 6) ^ rightRotate(e, 11) ^ rightRotate(e, 25)
            let ch = (e & f) ^ (~e & g)
            let temp1 = h &+ s1 &+ ch &+ k[i] &+ w[i]
            let s0 = rightRotate(a, 2) ^ rightRotate(a, 13) ^ rightRotate(a, 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let temp2 = s0 &+ maj
            
            h = g
            g = f
            f = e
            e = d &+ temp1
            d = c
            c = b
            b = a
            a = temp1 &+ temp2
        }
        
        // Compute the intermediate hash value
        h0 = h0 &+ a
        h1 = h1 &+ b
        h2 = h2 &+ c
        h3 = h3 &+ d
        h4 = h4 &+ e
        h5 = h5 &+ f
        h6 = h6 &+ g
        h7 = h7 &+ h
    }
    
    private func rightRotate(_ value: UInt32, _ amount: UInt32) -> UInt32 {
        return (value >> amount) | (value << (32 - amount))
    }
}