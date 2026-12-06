import SwiftUI
import Combine

// MARK: - Authentication View Model

/// View model for handling authentication UI state
@MainActor
class AuthenticationViewModel: ObservableObject {
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var displayName: String = ""
    @Published var isAuthenticated: Bool = false
    @Published var currentUser: UserAccount?
    @Published var errorMessage: String?
    @Published var isLoading: Bool = false
    @Published var showSignUpForm: Bool = false
    
    private let authService: AuthenticationServiceProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(authService: AuthenticationServiceProtocol) {
        self.authService = authService
        
        // Observe auth state changes
        authService.authState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                
                switch state {
                case .unauthenticated:
                    self.isAuthenticated = false
                    self.currentUser = nil
                case .authenticating:
                    self.isLoading = true
                case .authenticated(let user):
                    self.isAuthenticated = true
                    self.currentUser = user
                    self.isLoading = false
                    self.errorMessage = nil
                case .error(let message):
                    self.errorMessage = message
                    self.isLoading = false
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Actions
    
    func signIn() async {
        isLoading = true
        errorMessage = nil
        
        do {
            _ = try await authService.login(email: email, password: password)
            // State updated via publisher
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
    
    func signUp() async {
        isLoading = true
        errorMessage = nil
        
        do {
            _ = try await authService.createAccount(
                email: email,
                password: password,
                displayName: displayName.isEmpty ? nil : displayName
            )
            // State updated via publisher
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
    
    func signOut() async {
        isLoading = true
        
        do {
            try await authService.logout()
            // State updated via publisher
        } catch {
            errorMessage = error.localizedDescription
        }
        
        isLoading = false
    }
    
    func clearError() {
        errorMessage = nil
    }
    
    func toggleSignUpForm() {
        showSignUpForm.toggle()
        clearError()
    }
}

// MARK: - Authentication Views

/// Login/Signup screen
struct AuthenticationView: View {
    @StateObject private var viewModel: AuthenticationViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(authService: AuthenticationServiceProtocol) {
        _viewModel = StateObject(wrappedValue: AuthenticationViewModel(authService: authService))
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "person.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.accentColor)
                    
                    Text(viewModel.showSignUpForm ? "Create Account" : "Welcome Back")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text(viewModel.showSignUpForm 
                         ? "Sign up to sync your tunes and access the community library"
                         : "Sign in to sync your tunes and access the community library")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)
                
                // Form
                VStack(spacing: 16) {
                    // Email field
                    TextField("Email", text: $viewModel.email)
                        .textContentType(.emailAddress)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .padding(.horizontal)
                    
                    // Password field
                    SecureField("Password", text: $viewModel.password)
                        .textContentType(viewModel.showSignUpForm ? .newPassword : .password)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .padding(.horizontal)
                    
                    // Display name field (only for sign up)
                    if viewModel.showSignUpForm {
                        TextField("Display Name (optional)", text: $viewModel.displayName)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .padding(.horizontal)
                    }
                    
                    // Error message
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                            .padding(.horizontal)
                            .multilineTextAlignment(.center)
                    }
                    
                    // Action button
                    Button(action: {
                        Task {
                            if viewModel.showSignUpForm {
                                await viewModel.signUp()
                            } else {
                                await viewModel.signIn()
                            }
                        }
                    }) {
                        if viewModel.isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Text(viewModel.showSignUpForm ? "Create Account" : "Sign In")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.email.isEmpty || viewModel.password.isEmpty || viewModel.isLoading)
                    .padding(.horizontal)
                    
                    // Toggle sign in/sign up
                    Button(action: {
                        viewModel.toggleSignUpForm()
                    }) {
                        Text(viewModel.showSignUpForm
                             ? "Already have an account? Sign In"
                             : "Don't have an account? Sign Up")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)
                }
                
                Spacer()
                
                // Continue as guest option
                VStack(spacing: 8) {
                    Divider()
                    
                    Button(action: {
                        dismiss()
                    }) {
                        Text("Continue without account")
                            .font(.subheadline)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                    
                    Text("You can still use all local features without an account")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 20)
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            #endif
        }
    }
}

/// Account settings/profile view
struct AccountView: View {
    @StateObject private var viewModel: AccountViewModel
    @State private var showSignInSheet = false
    
    init(authService: AuthenticationServiceProtocol) {
        _viewModel = StateObject(wrappedValue: AccountViewModel(authService: authService))
    }
    
    var body: some View {
        List {
            if viewModel.isAuthenticated {
                // Signed in state
                Section(header: Text("Account")) {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .font(.title2)
                            .foregroundColor(.accentColor)
                        
                        VStack(alignment: .leading) {
                            Text(viewModel.currentUser?.displayName ?? "User")
                                .font(.headline)
                            
                            Text(viewModel.currentUser?.email ?? "")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section(header: Text("Cloud Features")) {
                    NavigationLink(destination: CloudSyncView()) {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Cloud Sync")
                                Text("Sync your profiles across devices")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        } icon: {
                            Image(systemName: "cloud.fill")
                                .foregroundColor(.blue)
                        }
                    }
                    
                    NavigationLink(destination: TuneLibraryView()) {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Tune Library")
                                Text("Browse community tunes")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        } icon: {
                            Image(systemName: "music.note.list")
                                .foregroundColor(.purple)
                        }
                    }
                }
                
                Section {
                    Button(role: .destructive, action: {
                        Task {
                            await viewModel.signOut()
                        }
                    }) {
                        Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                            .foregroundColor(.red)
                    }
                }
            } else {
                // Signed out state
                Section {
                    Button(action: {
                        showSignInSheet = true
                    }) {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Sign In")
                                Text("Create an account to sync your tunes")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        } icon: {
                            Image(systemName: "person.circle")
                                .foregroundColor(.accentColor)
                        }
                    }
                }
                
                Section(header: Text("Local Mode")) {
                    HStack {
                        Image(systemName: "iphone")
                            .foregroundColor(.orange)
                        
                        VStack(alignment: .leading) {
                            Text("Using Local Storage")
                                .font(.headline)
                            
                            Text("Your profiles are stored on this device only")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Account")
        .sheet(isPresented: $showSignInSheet) {
            AuthenticationView(authService: viewModel.authService)
        }
    }
}

// MARK: - Account View Model

/// View model for the account settings screen
@MainActor
class AccountViewModel: ObservableObject {
    @Published var isAuthenticated: Bool = false
    @Published var currentUser: UserAccount?
    
    let authService: AuthenticationServiceProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(authService: AuthenticationServiceProtocol) {
        self.authService = authService
        
        // Observe auth state changes
        authService.authState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                
                switch state {
                case .unauthenticated:
                    self.isAuthenticated = false
                    self.currentUser = nil
                case .authenticating:
                    break
                case .authenticated(let user):
                    self.isAuthenticated = true
                    self.currentUser = user
                case .error:
                    break
                }
            }
            .store(in: &cancellables)
    }
    
    func signOut() async {
        do {
            try await authService.logout()
        } catch {
            print("Failed to sign out: \(error)")
        }
    }
}

/// Cloud sync placeholder view
struct CloudSyncView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "cloud.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("Cloud Sync")
                .font(.title2)
            
            Text("Your profiles will be automatically synced to the cloud when you make changes.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Spacer()
        }
        .navigationTitle("Cloud Sync")
        .padding()
    }
}

/// Tune library placeholder view
struct TuneLibraryView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "music.note.list")
                .font(.system(size: 60))
                .foregroundColor(.purple)
            
            Text("Tune Library")
                .font(.title2)
            
            Text("Browse and download tunes shared by the community.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Spacer()
        }
        .navigationTitle("Tune Library")
        .padding()
    }
}

// MARK: - AppState Extensions for Authentication

// Note: AppState integration is handled by the main app entry point.
// The AccountView and AuthenticationView are self-contained and accept
// an AuthenticationServiceProtocol injection, so they can be wired into
// any app state container.

#Preview {
    AccountView(authService: MockAuthenticationService())
}