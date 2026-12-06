# Task #9: Account System & Authentication - Demo Guide

## Overview

This document provides step-by-step instructions for demonstrating the Account System & Authentication features implemented in Task #9.

## What Was Built

### Core Features
- ✅ Email/password authentication
- ✅ Account creation with validation
- ✅ Login/logout flow
- ✅ Session management with 30-day expiry
- ✅ Password hashing (SHA-256 for demo)
- ✅ Email format validation
- ✅ Password strength validation (min 8 characters)
- ✅ Session refresh capability
- ✅ Cloud feature availability checks
- ✅ Anonymous/local-only mode support

### Platform Implementations

#### iOS (Swift)
- `AuthModels.swift` - Domain models (UserAccount, Session, AuthenticationState)
- `AuthenticationService.swift` - Service protocol + LocalAuthenticationService + MockAuthenticationService
- `AuthenticationViews.swift` - SwiftUI views (AuthenticationView, AccountView)
- `AuthenticationServiceTests.swift` - Comprehensive test suite

#### Android (Kotlin)
- `AuthModels.kt` - Domain models (UserAccount, Session, AuthenticationState)
- `AuthenticationService.kt` - Service interface + LocalAuthenticationService + MockAuthenticationService
- `AuthenticationScreen.kt` - Jetpack Compose UI (AuthenticationScreen, AccountScreen)
- `AuthenticationServiceTest.kt` - Comprehensive test suite

## Demo Instructions

### Quick Start (No Hardware Required)

Both platforms use mock services by default, so you can demo without any backend or hardware.

#### iOS Demo

1. **Open the project in Xcode**
   ```bash
   cd /Users/andrewdesena/esc-tuner/ios
   open Package.swift  # Or create a new Xcode project and add the sources
   ```

2. **Run the tests**
   ```bash
   # In Xcode: Product > Test (Cmd+U)
   # Or via command line:
   swift test
   ```

3. **Interactive Demo Flow**
   - Launch the app
   - Navigate to Account settings
   - Tap "Sign In" or "Sign Up"
   - **Demo Account**: Use `test@esctuner.com` / `password123` (pre-populated in mock)
   - Or create a new account with any valid email and 8+ character password
   - Observe:
     - Account creation flow
     - Automatic login after signup
     - Session persistence
     - Logout functionality
     - Cloud features become available when authenticated

4. **Test Scenarios**
   - ✅ Create account with valid email/password
   - ✅ Try invalid email (e.g., "not-an-email") → Should show error
   - ✅ Try weak password (e.g., "short") → Should show error
   - ✅ Try duplicate email → Should show error
   - ✅ Login with correct credentials → Success
   - ✅ Login with wrong password → Error
   - ✅ Logout → Returns to unauthenticated state
   - ✅ Login again → Success

#### Android Demo

1. **Open the project in Android Studio**
   ```bash
   cd /Users/andrewdesena/esc-tuner/android
   # Open in Android Studio
   ```

2. **Run the tests**
   ```bash
   ./gradlew test
   ```

3. **Interactive Demo Flow**
   - Launch the app
   - Navigate to Account settings
   - Tap "Sign In" or "Sign Up"
   - **Demo Account**: Use `test@esctuner.com` / `password123` (pre-populated in mock)
   - Or create a new account
   - Observe the same flows as iOS

### Verification Script

Run the verification script to check all files are present:

```bash
cd /Users/andrewdesena/esc-tuner
./verify_auth.sh
```

Expected output:
```
🔐 ESC Tuner - Authentication System Verification (Task #9)
==========================================================

📱 Checking iOS authentication implementation...
  ✅ ios/ESCTuner/Sources/Models/AuthModels.swift
  ✅ ios/ESCTuner/Sources/Services/AuthenticationService.swift
  ✅ ios/ESCTuner/Sources/Views/AuthenticationViews.swift
  ✅ ios/ESCTuner/Tests/AuthenticationServiceTests.swift

🤖 Checking Android authentication implementation...
  ✅ android/app/src/main/java/com/esctuner/auth/AuthModels.kt
  ✅ android/app/src/main/java/com/esctuner/auth/AuthenticationService.kt
  ✅ android/app/src/main/java/com/esctuner/ui/AuthenticationScreen.kt
  ✅ android/app/test/java/com/esctuner/test/AuthenticationServiceTest.kt

🔍 Checking authentication features...
  ✅ iOS: Password hashing implemented
  ✅ iOS: Session management implemented
  ✅ Android: Password hashing implemented
  ✅ Android: Session management implemented
  ✅ iOS: Mock service for testing
  ✅ Android: Mock service for testing

🔨 Attempting iOS build verification...
  Swift found: swift-driver version 1.168.6 Apple Swift version 6.4.2
  ✅ iOS AuthModels.swift syntax check passed

==========================================================
✅ Authentication System Verification Complete!
```

## Test Coverage

### iOS Tests (AuthenticationServiceTests.swift)

**Account Creation Tests:**
- `testCreateAccount` - Valid account creation
- `testCreateAccountInvalidEmail` - Rejects invalid email format
- `testCreateAccountWeakPassword` - Rejects passwords < 8 chars
- `testCreateAccountDuplicateEmail` - Prevents duplicate emails
- `testCreateAccountCaseInsensitiveEmail` - Case-insensitive email check

**Login Tests:**
- `testLoginWithExistingAccount` - Successful login
- `testLoginInvalidCredentials` - Wrong email
- `testLoginWrongPassword` - Wrong password
- `testLoginEmailCaseInsensitive` - Case-insensitive login

**Logout Tests:**
- `testLogout` - Successful logout
- `testLogoutWhenNotAuthenticated` - Idempotent logout

**Session Management Tests:**
- `testSessionExpiry` - Expired session detection
- `testSessionNeedsRefresh` - Refresh threshold detection
- `testSessionDoesNotNeedRefresh` - Fresh session check
- `testRefreshSession` - Token refresh
- `testRefreshSessionWhenNotAuthenticated` - Error on refresh when logged out

**Account Lookup Tests:**
- `testGetAccountById` - Retrieve account by ID
- `testGetAccountByIdNotFound` - Handle missing account

**Cloud Feature Tests:**
- `testCloudFeatureAvailabilityWhenAuthenticated` - Features available
- `testCloudFeatureAvailabilityWhenNotAuthenticated` - Features locked

**Persistence Tests:**
- `testLocalServiceCreateAndLogin` - Local storage persistence
- `testLocalServiceSessionPersists` - Session survives app restart
- `testLocalServiceExpiredSessionCleared` - Expired sessions cleared

**Password Hasher Tests:**
- `testPasswordHashing` - Consistent hashing
- `testPasswordVerification` - Password verification
- `testPasswordStrengthValidation` - Strength checks
- `testEmailValidation` - Email format validation

### Android Tests (AuthenticationServiceTest.kt)

Mirrors iOS test coverage with equivalent test cases.

## Architecture Highlights

### Domain Models

**UserAccount:**
- Unique ID (UUID)
- Email (normalized to lowercase)
- Password hash (SHA-256)
- Display name (optional)
- Creation/update timestamps

**Session:**
- User ID
- Email
- Access token
- Refresh token
- Expiry timestamp (30 days)
- Refresh threshold (5 minutes before expiry)

**AuthenticationState:**
- Unauthenticated
- Authenticating
- Authenticated(user)
- Error(message)

### Service Protocol

```swift
protocol AuthenticationServiceProtocol {
    func createAccount(email: String, password: String, displayName: String?) async throws -> UserAccount
    func login(email: String, password: String) async throws -> Session
    func logout() async throws
    var authState: AnyPublisher<AuthenticationState, Never> { get }
    var currentSession: Session? { get }
    func refreshSession() async throws -> Session
    var isAuthenticated: Bool { get }
    func getAccount(id: UUID) async throws -> UserAccount?
}
```

### Security Notes

**For Production:**
- ⚠️ Replace SHA-256 with bcrypt or Argon2 with salt
- ⚠️ Implement proper token refresh with backend
- ⚠️ Add rate limiting for login attempts
- ⚠️ Implement account lockout after failed attempts
- ⚠️ Use HTTPS for all authentication calls
- ⚠️ Store tokens in Keychain (iOS) / Keystore (Android)
- ⚠️ Add biometric authentication option
- ⚠️ Implement password reset flow

**Current Implementation (Demo):**
- ✅ SHA-256 password hashing (simplified)
- ✅ Local storage for accounts
- ✅ Session persistence
- ✅ Input validation
- ✅ Error handling

## Integration Points

### Cloud Features (Requires Backend)

When a user is authenticated, the following features become available:

1. **Cloud Sync**
   - Sync profiles across devices
   - Automatic backup
   - Conflict resolution

2. **Tune Library**
   - Browse community tunes
   - Upload/download tunes
   - Search and filter

3. **Profile Sharing**
   - Share tunes with other users
   - Attribution tracking

### Local-Only Mode

When not authenticated:
- All local features work normally
- Profiles stored on device only
- No cloud sync
- No tune library access
- Export/import still available

## Future Enhancements

1. **Backend Integration**
   - Implement real authentication backend
   - JWT token-based authentication
   - Refresh token rotation

2. **Social Login**
   - Google Sign-In
   - Apple Sign-In
   - Facebook Login

3. **Password Reset**
   - Email-based password reset
   - Security questions

4. **Two-Factor Authentication**
   - SMS code
   - Authenticator app
   - Backup codes

5. **Account Management**
   - Change email
   - Change password
   - Delete account
   - Export account data

## Troubleshooting

### Common Issues

**Issue:** "Invalid email or password" on login
- **Solution:** Check email is correct, password is 8+ characters

**Issue:** "An account with this email already exists"
- **Solution:** Use a different email or login with existing account

**Issue:** Session expired immediately
- **Solution:** Check device time is correct, session expiry is 30 days

**Issue:** Can't create account
- **Solution:** Ensure email format is valid (user@example.com), password is 8+ chars

### Debug Mode

Enable debug logging to see authentication flow:

**iOS:**
```swift
// In AppState init
print("Auth state: \(authState)")
```

**Android:**
```kotlin
// In ViewModel
Log.d("AuthViewModel", "Auth state: $authState")
```