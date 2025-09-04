//
//  Readmate2App.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 8/27/25.
//

import SwiftUI

@main
struct Readmate2App: App {
    @StateObject private var authManager = AuthManager()
    
    var body: some Scene {
        WindowGroup {
            // Temporarily bypass authentication to show new design
            ContentView()
                .environmentObject(authManager)
            .onAppear {
                // Check authentication status on app launch
                if authManager.isAuthenticated {
                    print("User is authenticated")
                } else {
                    print("User needs to authenticate")
                }
            }
        }
    }
}
