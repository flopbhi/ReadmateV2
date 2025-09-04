//
//  NetworkService.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 9/2/25.
//

import Foundation
import SwiftUI

class NetworkService {
    static let shared = NetworkService()
    
    private let baseURL = "http://localhost:3000/api" // Update with your backend URL
    private var authToken: String?
    
    private init() {}
    
    // MARK: - Authentication
    
    func setAuthToken(_ token: String) {
        authToken = token
        // Store token securely (in real app, use Keychain)
        UserDefaults.standard.set(token, forKey: "authToken")
    }
    
    func getAuthToken() -> String? {
        return authToken ?? UserDefaults.standard.string(forKey: "authToken")
    }
    
    func clearAuthToken() {
        authToken = nil
        UserDefaults.standard.removeObject(forKey: "authToken")
    }
    
    // MARK: - Generic Request
    
    private func makeRequest<T: Decodable>(
        _ endpoint: String,
        method: String = "GET",
        body: Data? = nil
    ) async throws -> T {
        guard let url = URL(string: baseURL + endpoint) else {
            throw NetworkError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if let token = getAuthToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        if let body = body {
            request.httpBody = body
        }
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONDecoder().decode(BackendErrorResponse.self, from: data) {
                throw NetworkError.serverError(message: errorResponse.error)
            } else {
                throw NetworkError.statusCode(httpResponse.statusCode)
            }
        }
        
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
    
    // MARK: - Document API
    
    func getDocuments(page: Int = 1, limit: Int = 20, search: String = "") async throws -> [Document] {
        var endpoint = "/documents?page=\(page)&limit=\(limit)"
        if !search.isEmpty {
            endpoint += "&search=\(search.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
        }
        
        let response: BackendDocumentResponse = try await makeRequest(endpoint)
        return response.data.documents.map { backendDocument in
            Document(
                id: UUID(uuidString: backendDocument.id) ?? UUID(),
                title: backendDocument.title,
                fileName: backendDocument.file_name,
                fileType: backendDocument.file_type,
                fileSize: formatFileSize(backendDocument.file_size),
                pageCount: backendDocument.page_count,
                isSearchable: backendDocument.is_searchable,
                cloudStorageUrl: backendDocument.cloud_storage_url,
                createdAt: ISO8601DateFormatter().date(from: backendDocument.created_at) ?? Date()
            )
        }
    }
    
    func getDocument(id: String) async throws -> Document {
        let response: BackendDocumentDetailResponse = try await makeRequest("/documents/\(id)")
        let backendDocument = response.data.document
        return Document(
            id: UUID(uuidString: backendDocument.id) ?? UUID(),
            title: backendDocument.title,
            fileName: backendDocument.file_name,
            fileType: backendDocument.file_type,
            fileSize: formatFileSize(backendDocument.file_size),
            pageCount: backendDocument.page_count,
            isSearchable: backendDocument.is_searchable,
            cloudStorageUrl: backendDocument.cloud_storage_url,
            createdAt: ISO8601DateFormatter().date(from: backendDocument.created_at) ?? Date()
        )
    }
    
    func uploadDocument(_ data: Data, fileName: String, title: String) async throws -> Document {
        let boundary = "Boundary-\(UUID().uuidString)"
        var requestBody = Data()
        
        // Add file data
        requestBody.append("--\(boundary)\r\n".data(using: .utf8)!)
        requestBody.append("Content-Disposition: form-data; name=\"document\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        requestBody.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
        requestBody.append(data)
        requestBody.append("\r\n".data(using: .utf8)!)
        
        // Add title field
        requestBody.append("--\(boundary)\r\n".data(using: .utf8)!)
        requestBody.append("Content-Disposition: form-data; name=\"title\"\r\n\r\n".data(using: .utf8)!)
        requestBody.append(title.data(using: .utf8)!)
        requestBody.append("\r\n".data(using: .utf8)!)
        
        requestBody.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        var request = URLRequest(url: URL(string: baseURL + "/documents/upload")!)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        if let token = getAuthToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        request.httpBody = requestBody
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONDecoder().decode(BackendErrorResponse.self, from: data) {
                throw NetworkError.serverError(message: errorResponse.error)
            } else {
                throw NetworkError.statusCode(httpResponse.statusCode)
            }
        }
        
        let uploadResponse = try JSONDecoder().decode(BackendUploadResponse.self, from: data)
        let backendDocument = uploadResponse.document
        
        return Document(
            id: UUID(uuidString: backendDocument.id) ?? UUID(),
            title: backendDocument.title,
            fileName: backendDocument.file_name,
            fileType: backendDocument.file_type,
            fileSize: formatFileSize(backendDocument.file_size),
            pageCount: backendDocument.page_count,
            isSearchable: backendDocument.is_searchable,
            cloudStorageUrl: backendDocument.cloud_storage_url,
            createdAt: ISO8601DateFormatter().date(from: backendDocument.created_at) ?? Date()
        )
    }
    
    func deleteDocument(id: String) async throws {
        var request = URLRequest(url: URL(string: baseURL + "/documents/\(id)")!)
        request.httpMethod = "DELETE"
        
        if let token = getAuthToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.statusCode(httpResponse.statusCode)
        }
    }
    
    // MARK: - Annotation API
    
    func getAnnotations(documentId: String) async throws -> [Annotation] {
        let response: BackendAnnotationResponse = try await makeRequest("/documents/\(documentId)/annotations")
        return response.annotations.map { backendAnnotation in
            Annotation(
                id: UUID(uuidString: backendAnnotation.id) ?? UUID(),
                type: AnnotationType(rawValue: backendAnnotation.type) ?? .highlight,
                color: Color(hex: backendAnnotation.color) ?? .yellow,
                page: backendAnnotation.page_number,
                text: backendAnnotation.content,
                createdAt: ISO8601DateFormatter().date(from: backendAnnotation.created_at) ?? Date()
            )
        }
    }
    
    func addAnnotation(documentId: String, annotation: AnnotationRequest) async throws -> Annotation {
        let body = try JSONEncoder().encode(annotation)
        let response: BackendAnnotationDetailResponse = try await makeRequest("/documents/\(documentId)/annotations", method: "POST", body: body)
        let backendAnnotation = response.annotation
        
        return Annotation(
            id: UUID(uuidString: backendAnnotation.id) ?? UUID(),
            type: AnnotationType(rawValue: backendAnnotation.type) ?? .highlight,
            color: Color(hex: backendAnnotation.color) ?? .yellow,
            page: backendAnnotation.page_number,
            text: backendAnnotation.content,
            createdAt: ISO8601DateFormatter().date(from: backendAnnotation.created_at) ?? Date()
        )
    }
    
    func deleteAnnotation(annotationId: String) async throws {
        var request = URLRequest(url: URL(string: baseURL + "/documents/annotations/\(annotationId)")!)
        request.httpMethod = "DELETE"
        
        if let token = getAuthToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.statusCode(httpResponse.statusCode)
        }
    }
    
    // MARK: - Helper Methods
    
    private func formatFileSize(_ size: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(size))
    }
}

// MARK: - Backend Response Models

struct BackendDocumentResponse: Codable {
    let success: Bool
    let data: BackendDocumentData
}

struct BackendDocumentData: Codable {
    let documents: [BackendDocument]
    let pagination: BackendPagination
}

struct BackendPagination: Codable {
    let page: Int
    let limit: Int
    let total: Int
    let pages: Int
}

struct BackendDocumentDetailResponse: Codable {
    let success: Bool
    let data: BackendDocumentDetailData
}

struct BackendDocumentDetailData: Codable {
    let document: BackendDocument
}

struct BackendUploadResponse: Codable {
    let message: String
    let document: BackendDocument
}

struct BackendAnnotationResponse: Codable {
    let annotations: [BackendAnnotation]
}

struct BackendAnnotationDetailResponse: Codable {
    let message: String
    let annotation: BackendAnnotation
}

struct BackendErrorResponse: Codable {
    let error: String
}

// MARK: - Backend Data Models

struct BackendDocument: Codable {
    let id: String
    let title: String
    let file_name: String
    let file_type: String
    let file_size: Int
    let page_count: Int
    let is_searchable: Bool
    let cloud_storage_url: String?
    let created_at: String
}

struct BackendAnnotation: Codable {
    let id: String
    let type: String
    let color: String
    let page_number: Int
    let content: String
    let start_position: Int?
    let end_position: Int?
    let created_at: String
}

// MARK: - Request Models

struct AnnotationRequest: Codable {
    let type: String
    let color: String
    let page_number: Int
    let content: String
    let start_position: Int?
    let end_position: Int?
}

// MARK: - UIColor Extension for Hex Colors

extension UIColor {
    convenience init?(hex: String) {
        var hexString = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if hexString.hasPrefix("#") {
            hexString.remove(at: hexString.startIndex)
        }
        
        guard hexString.count == 6 else { return nil }
        
        var rgbValue: UInt64 = 0
        Scanner(string: hexString).scanHexInt64(&rgbValue)
        
        let red = CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0
        let green = CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0
        let blue = CGFloat(rgbValue & 0x0000FF) / 255.0
        
        self.init(red: red, green: green, blue: blue, alpha: 1.0)
    }
}

// MARK: - Error Types

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case statusCode(Int)
    case serverError(message: String)
    case decodingError(Error)
    case noAuthToken
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .statusCode(let code):
            return "Server returned status code: \(code)"
        case .serverError(let message):
            return message
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .noAuthToken:
            return "Authentication required"
        }
    }
}