//
//  AuthenticationView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 9/2/25.
//

import SwiftUI

struct AuthenticationView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var name = ""
    @State private var isLoginMode = true
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showError = false
    
    @EnvironmentObject var authManager: AuthManager
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text(isLoginMode ? "Welcome Back" : "Create Account")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text(isLoginMode ? "Sign in to access your documents" : "Join Readmate to start reading smarter")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    // Form
                    VStack(spacing: 16) {
                        if !isLoginMode {
                            TextField("Full Name", text: $name)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .autocapitalization(.words)
                        }
                        
                        TextField("Email Address", text: $email)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.emailAddress)
                            .autocapitalization(.none)
                        
                        SecureField("Password", text: $password)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        
                        if !isLoginMode {
                            SecureField("Confirm Password", text: $confirmPassword)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                    }
                    .padding(.horizontal)
                    
                    // Action Button
                    Button(action: handleAuth) {
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Text(isLoginMode ? "Sign In" : "Create Account")
                                .font(.headline)
                                .foregroundColor(.white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isLoading ? Color.blue.opacity(0.7) : Color.blue)
                    .cornerRadius(10)
                    .padding(.horizontal)
                    .disabled(isLoading || !isFormValid)
                    
                    // Toggle Mode
                    Button(action: { isLoginMode.toggle() }) {
                        Text(isLoginMode ? "Don't have an account? Sign up" : "Already have an account? Sign in")
                            .foregroundColor(.blue)
                    }
                    .padding()
                }
                .padding()
            }
            .navigationBarHidden(true)
            .alert("Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private var isFormValid: Bool {
        if isLoginMode {
            return !email.isEmpty && !password.isEmpty
        } else {
            return !name.isEmpty && !email.isEmpty && !password.isEmpty && password == confirmPassword
        }
    }
    
    private func handleAuth() {
        isLoading = true
        errorMessage = ""
        
        Task {
            do {
                if isLoginMode {
                    try await authManager.signIn(email: email, password: password)
                } else {
                    try await authManager.signUp(name: name, email: email, password: password)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    showError = true
                    isLoading = false
                }
            }
        }
    }
}

class AuthManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    
    private let networkService = NetworkService.shared
    
    init() {
        // Check if we have a stored token
        if networkService.getAuthToken() != nil {
            // Verify token is still valid by fetching user profile
            Task {
                await verifyToken()
            }
        }
    }
    
    func signUp(name: String, email: String, password: String) async throws {
        let url = URL(string: "http://localhost:3000/api/auth/signup")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let requestBody: [String: Any] = [
            "name": name,
            "email": email,
            "password": password
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AuthError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                throw AuthError.serverError(errorResponse.error)
            } else {
                throw AuthError.statusCode(httpResponse.statusCode)
            }
        }
        
        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: data)
        
        await MainActor.run {
            networkService.setAuthToken(authResponse.token)
            currentUser = authResponse.user
            isAuthenticated = true
        }
    }
    
    func signIn(email: String, password: String) async throws {
        let url = URL(string: "http://localhost:3000/api/auth/login")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let requestBody: [String: Any] = [
            "email": email,
            "password": password
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AuthError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                throw AuthError.serverError(errorResponse.error)
            } else {
                throw AuthError.statusCode(httpResponse.statusCode)
            }
        }
        
        let authResponse = try JSONDecoder().decode(AuthResponse.self, from: data)
        
        await MainActor.run {
            networkService.setAuthToken(authResponse.token)
            currentUser = authResponse.user
            isAuthenticated = true
        }
    }
    
    func signOut() {
        networkService.clearAuthToken()
        currentUser = nil
        isAuthenticated = false
    }
    
    private func verifyToken() async {
        guard let token = networkService.getAuthToken() else {
            await MainActor.run {
                isAuthenticated = false
            }
            return
        }
        
        do {
            let url = URL(string: "http://localhost:3000/api/auth/me")!
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                throw AuthError.invalidResponse
            }
            
            let user = try JSONDecoder().decode(User.self, from: data)
            await MainActor.run {
                currentUser = user
                isAuthenticated = true
            }
        } catch {
            await MainActor.run {
                networkService.clearAuthToken()
                isAuthenticated = false
            }
        }
    }
}

// Response Models
struct AuthResponse: Codable {
    let success: Bool
    let message: String
    let token: String
    let user: User
}

struct User: Codable {
    let id: UUID
    let name: String
    let email: String
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id, name, email
        case createdAt = "created_at"
    }
}

struct ErrorResponse: Codable {
    let error: String
}

// Error Types
enum AuthError: Error, LocalizedError {
    case invalidResponse
    case statusCode(Int)
    case serverError(String)
    case networkError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .statusCode(let code):
            return "Server returned status code: \(code)"
        case .serverError(let message):
            return message
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}

#Preview {
    AuthenticationView()
        .environmentObject(AuthManager())
}