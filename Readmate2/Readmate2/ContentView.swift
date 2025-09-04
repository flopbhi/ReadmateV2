//
//  ContentView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 8/27/25.
//

import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import PDFKit
import VisionKit
import Vision
import UIKit

// MARK: - Enhanced Data Models
struct DocumentItem: Identifiable {
    let id = UUID()
    let name: String
    let fileType: String
    let content: String
    let url: URL?
    let dateAdded: Date
    let source: DocumentSource
    
    init(name: String, fileType: String = "Unknown", content: String = "", url: URL? = nil, source: DocumentSource = .imported) {
        self.name = name
        self.fileType = fileType
        self.content = content
        self.url = url
        self.dateAdded = Date()
        self.source = source
    }
}

enum DocumentSource {
    case imported, scanned, url
}

struct MessageItem: Identifiable {
    let id = UUID()
    let text: String
}

// MARK: - Shared Document Manager
class DocumentManager: ObservableObject {
    @Published var documents: [DocumentItem] = [
        DocumentItem(name: "Document 1.pdf", fileType: "PDF", content: "Sample content for Document 1"),
        DocumentItem(name: "Research Paper.docx", fileType: "DOCX", content: "Sample content for Research Paper"),
        DocumentItem(name: "Meeting Notes.txt", fileType: "TXT", content: "Sample content for Meeting Notes")
    ]
    
    func addDocument(_ document: DocumentItem) {
        DispatchQueue.main.async {
            self.documents.insert(document, at: 0)  // Insert at beginning for newest first
            print("Added document: \(document.name) with content length: \(document.content.count)")
        }
    }
    
    func removeDocument(withName name: String) {
        DispatchQueue.main.async {
            self.documents.removeAll { $0.name == name }
        }
    }
    
    func getDocumentContent(for name: String) -> String? {
        return documents.first(where: { $0.name == name })?.content
    }
    
    func getAllDocumentsContent() -> String {
        return documents.map { "\($0.name):\n\($0.content)\n\n" }.joined()
    }
}

// MARK: - Welcome Screen
struct WelcomeScreen: View {
    let onDismiss: () -> Void
    
    var body: some View {
        ZStack {
            // Background
            Color.black.opacity(0.95)
                .ignoresSafeArea()
            
            VStack(spacing: 30) {
                Spacer()
                
                // App Icon and Title
                VStack(spacing: 20) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 80))
                        .foregroundColor(.blue)
                    
                    VStack(spacing: 8) {
                        Text("Welcome to Readmate")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text("Your AI-Powered Document Assistant")
                            .font(.title3)
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                
                // Features
                VStack(spacing: 20) {
                    FeatureRow(
                        icon: "folder.fill",
                        title: "Smart Library",
                        description: "Import and organize documents from files, photos, and web URLs",
                        color: .green
                    )
                    
                    FeatureRow(
                        icon: "viewfinder",
                        title: "Document Scanner",
                        description: "Scan physical documents and extract text with OCR technology",
                        color: .blue
                    )
                    
                    FeatureRow(
                        icon: "brain.head.profile",
                        title: "AI Assistant",
                        description: "Ask questions about your documents and get intelligent answers",
                        color: .purple
                    )
                }
                .padding(.horizontal, 40)
                
                Spacer()
                
                // Get Started Button
                Button(action: onDismiss) {
                    Text("Get Started")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [.blue, .purple]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(12)
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
            }
        }
    }
}

// MARK: - Feature Row Component
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.1))
                .cornerRadius(10)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.leading)
            }
            
            Spacer()
        }
    }
}

struct ContentView: View {
    @StateObject private var documentManager = DocumentManager()
    @State private var aiInput = ""
    @State private var showDeleteAlert = false
    @State private var documentToDelete: String?
    @State private var showWelcomeScreen = true
    @State private var selectedTab = 0
    
    var body: some View {
        ZStack {
        TabView(selection: $selectedTab) {
                // Library Tab
                LibraryTabView(documentManager: documentManager, documentToDelete: $documentToDelete, showDeleteAlert: $showDeleteAlert)
                .tabItem {
                        Image(systemName: "folder.fill")
                        Text("Library")
                }
                .tag(0)
            
                // Scanner Tab
                ScannerTabView(documentManager: documentManager)
                .tabItem {
                        Image(systemName: "viewfinder")
                        Text("Scanner")
                }
                .tag(1)
            
            // AI Assistant Tab
                AIAssistantTabView(aiInput: $aiInput, documentManager: documentManager)
                .tabItem {
                        Image(systemName: "brain.head.profile")
                    Text("AI Assistant")
                }
                .tag(2)
            }
            .accentColor(.blue)
            .preferredColorScheme(.dark)
            .gesture(
                DragGesture()
                    .onEnded { value in
                        let threshold: CGFloat = 50
                        
                        if value.translation.width > threshold {
                            // Swiping right - go to previous tab (with looping)
                            withAnimation(.easeInOut(duration: 0.3)) {
                                selectedTab = selectedTab == 0 ? 2 : selectedTab - 1
                            }
                        } else if value.translation.width < -threshold {
                            // Swiping left - go to next tab (with looping)
                            withAnimation(.easeInOut(duration: 0.3)) {
                                selectedTab = selectedTab == 2 ? 0 : selectedTab + 1
                            }
                        }
                    }
            )
            .alert("Delete Document", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                if let docName = documentToDelete {
                    documentManager.removeDocument(withName: docName)
                }
                documentToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                documentToDelete = nil
            }
        } message: {
            Text("Are you sure you want to delete \"\(documentToDelete ?? "")\"?")
        }
            
            // Welcome Screen Overlay
            if showWelcomeScreen {
                WelcomeScreen {
                    withAnimation(.easeOut(duration: 0.5)) {
                        showWelcomeScreen = false
                    }
                }
                .transition(AnyTransition.opacity)
                .zIndex(1000)
            }
        }
    }
}

// MARK: - Library Tab View (Full Screen)
struct LibraryTabView: View {
    @ObservedObject var documentManager: DocumentManager
    @Binding var documentToDelete: String?
    @Binding var showDeleteAlert: Bool
    @State private var showingImportOptions = false
    @State private var showingDocumentPicker = false
    @State private var showingPhotoPicker = false
    @State private var showingURLImport = false
    @State private var urlToImport = ""
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Document List
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if documentManager.documents.isEmpty {
            VStack(spacing: 20) {
                                Image(systemName: "folder")
                    .font(.system(size: 60))
                                    .foregroundColor(.green)
                
                                Text("Your Library is Empty")
                    .font(.title2)
                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                
                                Text("Add your first document to get started")
                                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                                
                                Button(action: { showingImportOptions = true }) {
                                    HStack {
                                        Image(systemName: "plus")
                                        Text("Add Document")
                                    }
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(Color.green)
                                    .cornerRadius(25)
                                }
                                .padding(.top, 8)
                            }
                            .padding(40)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ForEach(documentManager.documents) { document in
                                NavigationLink(destination: EnhancedDocumentDetailView(document: document)) {
                                    SimpleDocumentRow(
                                        document: document,
                                        onDelete: {
                                            documentToDelete = document.name
                                            showDeleteAlert = true
                                        }
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    .padding(20)
                }
                .background(Color(.systemBackground))
            }
            .navigationTitle("Library")
            .navigationBarItems(trailing: 
                Button(action: { showingImportOptions = true }) {
                    Image(systemName: "plus")
                        .font(.title2)
                        .foregroundColor(.green)
                }
            )
            .actionSheet(isPresented: $showingImportOptions) {
                ActionSheet(
                    title: Text("Add Document"),
                    message: Text("Choose how you'd like to add a document"),
                    buttons: [
                        .default(Text("Import from Files")) {
                            showingDocumentPicker = true
                        },
                        .default(Text("Import from Photos")) {
                            showingPhotoPicker = true
                        },
                        .default(Text("Import from URL")) {
                            showingURLImport = true
                        },
                        .cancel()
                    ]
                )
            }
            .fileImporter(
                isPresented: $showingDocumentPicker,
                allowedContentTypes: [.pdf, .plainText, .rtf, .data],
                allowsMultipleSelection: true
            ) { result in
                handleFileImport(result: result)
            }
            .photosPicker(
                isPresented: $showingPhotoPicker,
                selection: $selectedPhotoItems,
                maxSelectionCount: 5,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) {
                handlePhotoImport()
            }
            .alert("Import from URL", isPresented: $showingURLImport) {
                TextField("Enter URL", text: $urlToImport)
                Button("Import") {
                    handleURLImport()
                }
                Button("Cancel", role: .cancel) {
                    urlToImport = ""
                }
            } message: {
                Text("Enter a URL to import content from")
            }
        }
    }
    
    private func handleFileImport(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            for url in urls {
                Task {
                    await importFileFromURL(url)
                }
            }
        case .failure(let error):
            print("File import failed: \(error.localizedDescription)")
        }
    }
    
    private func handlePhotoImport() {
        Task {
            for item in selectedPhotoItems {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let fileName = "Photo_\(Date().timeIntervalSince1970).jpg"
                    
                    // Create more detailed content for photos
                    let formatter = ByteCountFormatter()
                    formatter.allowedUnits = [.useKB, .useMB]
                    formatter.countStyle = .file
                    let fileSize = formatter.string(fromByteCount: Int64(data.count))
                    
                    let content = """
                    Photo imported successfully from Photos library.
                    
                    📷 Image Details:
                    • File size: \(fileSize)
                    • Format: JPEG
                    • Imported: \(Date().formatted(date: .abbreviated, time: .shortened))
                    • Source: iOS Photos Library
                    
                    This image has been imported and is ready for viewing and processing. You can use this image with the AI Assistant for analysis or questions about the visual content.
                    """
                    
                    let newDocument = DocumentItem(
                        name: fileName,
                        fileType: "Imported Photo",
                        content: content,
                        source: .imported
                    )
                    documentManager.addDocument(newDocument)
                    print("Photo imported: \(fileName) with \(data.count) bytes")
                }
            }
            await MainActor.run {
                selectedPhotoItems = []
            }
        }
    }
    
    private func handleURLImport() {
        guard !urlToImport.isEmpty, let url = URL(string: urlToImport) else {
            print("Invalid URL")
            return
        }
        
        Task {
            await importContentFromURL(url)
            await MainActor.run {
                urlToImport = ""
            }
        }
    }
    
    private func importFileFromURL(_ url: URL) async {
        do {
            // Start accessing security-scoped resource
            let isSecuredURL = url.startAccessingSecurityScopedResource()
            defer {
                if isSecuredURL {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            
            let data = try Data(contentsOf: url)
            let fileName = url.lastPathComponent
            let fileExtension = url.pathExtension.uppercased()
            
            var content = ""
            var fileType = fileExtension.isEmpty ? "Document" : fileExtension
            
            // Enhanced content extraction based on file type
            print("Processing file: \(fileName) with extension: \(fileExtension)")
            
            switch fileExtension {
            case "TXT", "MD", "CSV", "LOG":
                content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) ?? "Could not read text content - \(data.count) bytes"
                print("Text file content length: \(content.count)")
                
            case "RTF":
                if let attributedString = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
                    content = attributedString.string
                } else {
                    content = "Could not read RTF content - \(data.count) bytes"
                }
                
            case "PDF":
                if let pdfDocument = PDFDocument(data: data) {
                    var pdfContent = ""
                    for pageIndex in 0..<pdfDocument.pageCount {
                        if let page = pdfDocument.page(at: pageIndex) {
                            let pageText = page.string ?? ""
                            pdfContent += pageText
                            if !pageText.isEmpty {
                                pdfContent += "\n\n--- Page \(pageIndex + 1) ---\n\n"
                            }
                        }
                    }
                    content = pdfContent.isEmpty ? "PDF file - \(pdfDocument.pageCount) pages (no extractable text content)" : pdfContent
                    fileType = "PDF (\(pdfDocument.pageCount) pages)"
                    print("PDF content extracted: \(content.count) characters")
                } else {
                    content = "Could not read PDF content - \(data.count) bytes"
                }
                
            case "DOCX", "DOC":
                content = "Microsoft Word document imported successfully.\n\nFile size: \(data.count) bytes\nNote: Full text extraction from Word documents requires additional processing. The document has been imported and can be processed by external tools."
                fileType = "Word Document"
                
            case "JSON":
                if let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []),
                   let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted),
                   let jsonString = String(data: prettyData, encoding: .utf8) {
                    content = jsonString
                } else {
                    content = String(data: data, encoding: .utf8) ?? "Could not parse JSON - \(data.count) bytes"
                }
                
            case "HTML", "HTM":
                content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) ?? "Could not read HTML content"
                fileType = "HTML Document"
                
            case "XML":
                content = String(data: data, encoding: .utf8) ?? "Could not read XML content"
                fileType = "XML Document"
                
            case "JS", "TS", "SWIFT", "PY", "JAVA", "CPP", "C", "H":
                content = String(data: data, encoding: .utf8) ?? "Could not read code file"
                fileType = "Code File (\(fileExtension))"
                
            case "":
                // No extension - try to read as text
                if let textContent = String(data: data, encoding: .utf8) {
                    content = textContent
                    fileType = "Text Document"
                } else {
                    content = "Binary file without extension - \(data.count) bytes"
                    fileType = "Unknown File"
                }
                
            default:
                // Try to read as text first
                if let textContent = String(data: data, encoding: .utf8), 
                   !textContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    content = textContent
                    fileType = "\(fileExtension) Text File"
                } else {
                    content = "Binary file imported successfully.\n\nFile type: \(fileExtension)\nSize: \(data.count) bytes\n\nThis appears to be a binary file. The file has been imported and is available for processing."
                    fileType = "\(fileExtension) File"
                }
            }
            
            print("Final content length: \(content.count) characters")
            
            let newDocument = DocumentItem(
                name: fileName,
                fileType: fileType,
                content: content,
                url: url,
                source: .imported
            )
            
            documentManager.addDocument(newDocument)
        } catch {
            print("Failed to import file: \(error.localizedDescription)")
        }
    }
    
    private func importContentFromURL(_ url: URL) async {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            let fileName = url.lastPathComponent.isEmpty ? "Web Content - \(url.host ?? "Unknown")" : url.lastPathComponent
            
            var content = ""
            var fileType = "Web Content"
            
            // Check content type from response
            if let httpResponse = response as? HTTPURLResponse,
               let contentType = httpResponse.value(forHTTPHeaderField: "Content-Type") {
                
                if contentType.contains("text/html") {
                    content = String(data: data, encoding: .utf8) ?? "Could not decode HTML content"
                    fileType = "Web Page (HTML)"
                } else if contentType.contains("application/json") {
                    if let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []),
                       let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted),
                       let jsonString = String(data: prettyData, encoding: .utf8) {
                        content = jsonString
                    } else {
                        content = String(data: data, encoding: .utf8) ?? "Could not parse JSON from URL"
                    }
                    fileType = "JSON from Web"
                } else if contentType.contains("text/") {
                    content = String(data: data, encoding: .utf8) ?? "Could not decode text content"
                    fileType = "Text from Web"
                } else {
                    content = String(data: data, encoding: .utf8) ?? "Binary content from web - \(data.count) bytes"
                    fileType = "Web Resource"
                }
            } else {
                // No content type, try to decode as text
                content = String(data: data, encoding: .utf8) ?? "Binary content from web - \(data.count) bytes"
            }
            
            // Add metadata to content
            let enhancedContent = """
            Content imported from: \(url.absoluteString)
            
            📡 Import Details:
            • Source: \(url.host ?? "Unknown host")
            • Content Type: \(fileType)
            • Size: \(data.count) bytes
            • Imported: \(Date().formatted(date: .abbreviated, time: .shortened))
            
            --- Content ---
            
            \(content)
            """
            
            let newDocument = DocumentItem(
                name: fileName,
                fileType: fileType,
                content: enhancedContent,
                url: url,
                source: .url
            )
            
            documentManager.addDocument(newDocument)
            print("URL content imported: \(fileName) with \(data.count) bytes")
        } catch {
            print("Failed to import from URL: \(error.localizedDescription)")
            
            // Create error document
            let errorContent = """
            Failed to import content from URL.
            
            🚫 Error Details:
            • URL: \(url.absoluteString)
            • Error: \(error.localizedDescription)
            • Attempted: \(Date().formatted(date: .abbreviated, time: .shortened))
            
            Please check the URL and your internet connection, then try again.
            """
            
            let errorDocument = DocumentItem(
                name: "Failed Import - \(url.host ?? "Unknown")",
                fileType: "Import Error",
                content: errorContent,
                url: url,
                source: .url
            )
            
            await MainActor.run {
                documentManager.addDocument(errorDocument)
            }
        }
    }
}

// MARK: - Scanner Tab View (Full Screen)
struct ScannerTabView: View {
    @ObservedObject var documentManager: DocumentManager
    @State private var showingPhotoPicker = false
    @State private var showingDocumentPicker = false
    @State private var showingDocumentScanner = false
    @State private var showingCamera = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 40) {
                Spacer()
                
                // Large Viewfinder
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(.secondarySystemBackground))
                        .frame(height: 320)
                        .overlay(
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(Color.blue, style: StrokeStyle(lineWidth: 3, dash: [12, 8]))
                        )
                    
                    VStack(spacing: 20) {
                        Image(systemName: "viewfinder")
                            .font(.system(size: 80, weight: .ultraLight))
                            .foregroundColor(.blue)
                        
                        VStack(spacing: 8) {
                            Text("Ready to Scan")
                    .font(.title2)
                    .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Text("Position your document within the viewfinder")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(.horizontal, 30)
                
                // Action Buttons
                VStack(spacing: 16) {
                    Button(action: {
                        showingDocumentScanner = true
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "camera.fill")
                                .font(.title2)
                            Text("Scan Document")
                                .font(.headline)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue)
                        .cornerRadius(12)
                    }
                    
                    Button(action: { showingDocumentPicker = true }) {
                        HStack(spacing: 12) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.title2)
                            Text("Upload from Files")
                                .font(.headline)
                        }
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(.quaternarySystemFill))
                        .cornerRadius(12)
                    }
                    
                    Button(action: { showingPhotoPicker = true }) {
                        HStack(spacing: 12) {
                            Image(systemName: "photo.fill")
                                .font(.title2)
                            Text("Import from Photos")
                                .font(.headline)
                        }
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(.quaternarySystemFill))
                        .cornerRadius(12)
                    }
                    
                    Button(action: { showingCamera = true }) {
                        HStack(spacing: 12) {
                            Image(systemName: "camera.on.rectangle")
                                .font(.title2)
                            Text("Take Photo")
                                .font(.headline)
                        }
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(.quaternarySystemFill))
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 30)
                
                Spacer()
            }
            .navigationTitle("Scanner")
            .background(Color(.systemBackground))
            .fileImporter(
                isPresented: $showingDocumentPicker,
                allowedContentTypes: [.pdf, .plainText, .rtf, .data, .image],
                allowsMultipleSelection: true
            ) { result in
                handleScannerFileImport(result: result)
            }
            .photosPicker(
                isPresented: $showingPhotoPicker,
                selection: $selectedPhotoItems,
                maxSelectionCount: 10,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) {
                handleScannerPhotoImport()
            }
            .sheet(isPresented: $showingDocumentScanner) {
                DocumentScannerViewRepresentable(documentManager: documentManager)
            }
            .sheet(isPresented: $showingCamera) {
                CameraViewRepresentable(documentManager: documentManager)
            }
        }
    }
    
    private func handleScannerFileImport(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            for url in urls {
                Task {
                    await importScannedFile(url)
                }
            }
        case .failure(let error):
            print("Scanner file import failed: \(error.localizedDescription)")
        }
    }
    
    private func handleScannerPhotoImport() {
        Task {
            for item in selectedPhotoItems {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let fileName = "Photo_\(Date().timeIntervalSince1970).jpg"
                    
                    // Create detailed content for scanned photos
                    let formatter = ByteCountFormatter()
                    formatter.allowedUnits = [.useKB, .useMB]
                    formatter.countStyle = .file
                    let fileSize = formatter.string(fromByteCount: Int64(data.count))
                    
                    let content = """
                    Photo imported via Scanner for processing.
                    
                    📷 Image Details:
                    • File size: \(fileSize)
                    • Format: JPEG
                    • Imported: \(Date().formatted(date: .abbreviated, time: .shortened))
                    • Source: iOS Photos Library (Scanner)
                    
                    This image was imported through the Scanner tab and is ready for text extraction and analysis.
                    """
                    
                    let scannedPhotoDocument = DocumentItem(
                        name: fileName,
                        fileType: "Image",
                        content: content,
                        source: .scanned
                    )
                    await MainActor.run {
                        documentManager.addDocument(scannedPhotoDocument)
                    }
                }
            }
            await MainActor.run {
                selectedPhotoItems = []
            }
        }
    }
    
    private func importScannedFile(_ url: URL) async {
        do {
            // Start accessing security-scoped resource
            let isSecuredURL = url.startAccessingSecurityScopedResource()
            defer {
                if isSecuredURL {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            
            let data = try Data(contentsOf: url)
            let fileName = url.lastPathComponent
            let fileExtension = url.pathExtension.uppercased()
            
            var content = ""
            var fileType = fileExtension.isEmpty ? "Document" : fileExtension
            
            // Enhanced content extraction for scanned files
            switch fileExtension {
            case "TXT", "MD", "CSV", "LOG":
                content = String(data: data, encoding: .utf8) ?? "Could not read text content"
                
            case "RTF":
                if let attributedString = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
                    content = attributedString.string
                } else {
                    content = "Could not read RTF content"
                }
                
            case "PDF":
                if let pdfDocument = PDFDocument(data: data) {
                    var pdfContent = ""
                    for pageIndex in 0..<pdfDocument.pageCount {
                        if let page = pdfDocument.page(at: pageIndex) {
                            pdfContent += page.string ?? ""
                            pdfContent += "\n\n"
                        }
                    }
                    content = pdfContent.isEmpty ? "PDF file - \(pdfDocument.pageCount) pages (no extractable text content)" : pdfContent
                    fileType = "PDF (\(pdfDocument.pageCount) pages)"
                } else {
                    content = "Could not read PDF content"
                }
                
            case "JSON":
                if let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []),
                   let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted),
                   let jsonString = String(data: prettyData, encoding: .utf8) {
                    content = jsonString
                } else {
                    content = String(data: data, encoding: .utf8) ?? "Could not parse JSON"
                }
                
            default:
                // Try to read as text first for unknown file types
                if let textContent = String(data: data, encoding: .utf8), 
                   !textContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    content = textContent
                    fileType = fileExtension.isEmpty ? "Text Document" : "\(fileExtension) Text File"
                } else {
                    content = "Binary file - \(data.count) bytes. File type: \(fileExtension)"
                    fileType = fileExtension.isEmpty ? "Binary File" : "\(fileExtension) File"
                }
            }
            
            let scannedFileDocument = DocumentItem(
                name: fileName,
                fileType: fileType,
                content: content,
                url: url,
                source: .scanned
            )
            
            await MainActor.run {
                documentManager.addDocument(scannedFileDocument)
            }
        } catch {
            print("Failed to import scanned file: \(error.localizedDescription)")
        }
    }
}

// MARK: - AI Assistant Tab View (Full Screen)
struct AIAssistantTabView: View {
    @Binding var aiInput: String
    @ObservedObject var documentManager: DocumentManager
    @State private var messages: [MessageItem] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Chat Area
                ScrollView {
                    if messages.isEmpty {
                        VStack(spacing: 30) {
                            Spacer()
                            
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 80, weight: .ultraLight))
                                .foregroundColor(.purple)
                            
                            VStack(spacing: 12) {
                                Text("AI Assistant")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Text("Ask me anything about your documents and I'll help you find the answers")
                                    .font(.title3)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                                    .lineLimit(3)
                            }
                            
                            VStack(spacing: 8) {
                                Text("Try asking:")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                VStack(spacing: 4) {
                                    Text("• \"Summarize this document\"")
                                    Text("• \"What are the key points?\"")
                                    Text("• \"Find information about...\"")
                                }
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                        }
                        .padding(40)
                    } else {
                        LazyVStack(spacing: 16) {
                            ForEach(messages) { message in
                                HStack {
                                    Spacer()
                                    Text(message.text)
                                        .font(.body)
                                        .padding(16)
                                        .background(Color.purple)
                                        .foregroundColor(.white)
                                        .cornerRadius(18)
                                        .frame(maxWidth: .infinity * 0.75, alignment: .trailing)
                                }
                            }
                        }
                        .padding(20)
                    }
                }
                
                Divider()
                
                // Input Area
                HStack(spacing: 12) {
                    TextField("Ask about your documents...", text: $aiInput)
                        .font(.body)
                        .padding(16)
                        .background(Color(.quaternarySystemFill))
                        .cornerRadius(25)
                    
                    Button(action: {
                        if !aiInput.isEmpty {
                            let userMessage = aiInput
                            messages.append(MessageItem(text: "You: " + userMessage))
                            
                            // Simulate AI response with access to document content
                            let availableContent = documentManager.getAllDocumentsContent()
                            let aiResponse = generateAIResponse(for: userMessage, withContext: availableContent)
                            messages.append(MessageItem(text: "AI: " + aiResponse))
                            
                            aiInput = ""
                        }
                    }) {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.white)
                            .padding(14)
                            .background(aiInput.isEmpty ? Color.gray : Color.purple)
                            .clipShape(Circle())
                    }
                    .disabled(aiInput.isEmpty)
                }
                .padding(20)
                .background(Color(.systemBackground))
            }
            .navigationTitle("AI Assistant")
            .background(Color(.systemBackground))
        }
    }
    
    private func generateAIResponse(for question: String, withContext context: String) -> String {
        // Simple AI simulation that uses document content
        let lowercaseQuestion = question.lowercased()
        
        if lowercaseQuestion.contains("document") || lowercaseQuestion.contains("file") {
            let docCount = documentManager.documents.count
            return "I can see you have \(docCount) documents in your library. I can help you analyze their content. What specific information are you looking for?"
        } else if lowercaseQuestion.contains("content") || lowercaseQuestion.contains("what") {
            if !context.isEmpty {
                let preview = String(context.prefix(200))
                return "Based on your documents, here's what I found: \(preview)... Would you like me to analyze any specific document?"
            } else {
                return "You don't have any document content loaded yet. Please import some documents first!"
            }
        } else if lowercaseQuestion.contains("summary") || lowercaseQuestion.contains("summarize") {
            if !context.isEmpty {
                return "Here's a summary of your documents: You have content from various sources including imported files and scanned documents. The total content is about \(context.count) characters. Would you like me to focus on a specific document?"
            } else {
                return "No documents to summarize. Please import some documents first!"
            }
        } else {
            return "I can help you analyze your documents! Try asking me to 'summarize my documents' or 'what content do I have?'"
        }
    }
}

// MARK: - Document Row with Sticky Note Popup
struct DocumentRowWithPopup: View {
    let document: DocumentItem
    let onDelete: () -> Void
    @State private var showContentPopup = false
    
    var body: some View {
        ZStack {
            // Document row
            HStack(spacing: 12) {
                // Document icon based on type and source
                Image(systemName: iconForDocument(document))
                    .foregroundColor(colorForDocument(document))
                    .font(.title3)
                    .frame(width: 24, height: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(document.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    HStack {
                        Text(document.fileType)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        
                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        
                        Text("\(document.content.count) chars")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        
                        if document.source != .imported {
                            Text("•")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            
                            Text(document.source == .scanned ? "Scanned" : "URL")
                                .font(.system(size: 12))
                                .foregroundColor(document.source == .scanned ? .blue : .purple)
                        }
                    }
                }
                
                Spacer()
                
                // Navigation indicator
                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
            }
            .padding(16)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(.separator), lineWidth: 0.5)
            )
            .contextMenu {
                Button("Delete", role: .destructive) {
                    onDelete()
                }
            }
            
            // Sticky note popup
            if showContentPopup {
                VStack {
                    Spacer()
                    
                    StickyNoteView(document: document) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showContentPopup = false
                        }
                    }
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .move(edge: .bottom).combined(with: .opacity)
                    ))
                    .zIndex(1000)
                }
            }
        }
    }
    
    private func iconForDocument(_ document: DocumentItem) -> String {
        switch document.source {
        case .scanned:
            return "doc.viewfinder"
        case .url:
            return "link"
        case .imported:
            let lowercasedType = document.fileType.lowercased()
            switch lowercasedType {
            case let type where type.contains("pdf"): return "doc.text.fill"
            case let type where type.contains("image"): return "photo.fill"
            case "jpg", "png": return "photo.fill"
            case "txt", "md": return "doc.plaintext.fill"
            default: return "doc.fill"
            }
        }
    }
    
    private func colorForDocument(_ document: DocumentItem) -> Color {
        switch document.source {
        case .scanned: return .blue
        case .url: return .purple
        case .imported: return .green
        }
    }
}

// MARK: - Sticky Note View
struct StickyNoteView: View {
    let document: DocumentItem
    let onClose: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Sticky note header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(document.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    Text(document.fileType)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 18))
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.yellow.opacity(0.1))
            
            // Content area
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if document.content.isEmpty {
                        Text("No content available")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .italic()
                    } else {
                        Text(document.content)
                            .font(.system(size: 13))
                            .foregroundColor(.primary)
                            .textSelection(.enabled)
                    }
                }
                .padding(16)
            }
            .frame(maxHeight: 300)
        }
        .background(Color.yellow.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.yellow.opacity(0.3), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }
}

// MARK: - Simple Document Row Component (for NavigationLink)
struct SimpleDocumentRow: View {
    let document: DocumentItem
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Document icon based on type and source
            Image(systemName: iconForDocument(document))
                .foregroundColor(colorForDocument(document))
                .font(.title3)
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(document.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                HStack {
                    Text(document.fileType)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Text("\(document.content.count) chars")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    if document.source != .imported {
                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        
                        Text(document.source == .scanned ? "Scanned" : "URL")
                            .font(.system(size: 12))
                            .foregroundColor(document.source == .scanned ? .blue : .purple)
                    }
                }
            }
            
            Spacer()
            
            // Navigation indicator
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
                .font(.system(size: 12))
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.separator), lineWidth: 0.5)
        )
        .contextMenu {
            Button("Delete", role: .destructive) {
                onDelete()
            }
        }
    }
    
    private func iconForDocument(_ document: DocumentItem) -> String {
        switch document.source {
        case .scanned:
            return "doc.viewfinder"
        case .url:
            return "link"
        case .imported:
            let lowercasedType = document.fileType.lowercased()
            switch lowercasedType {
            case let type where type.contains("pdf"): return "doc.text.fill"
            case let type where type.contains("image"): return "photo.fill"
            case "jpg", "png": return "photo.fill"
            case "txt", "md": return "doc.plaintext.fill"
            default: return "doc.fill"
            }
        }
    }
    
    private func colorForDocument(_ document: DocumentItem) -> Color {
        switch document.source {
        case .scanned: return .blue
        case .url: return .purple
        case .imported: return .green
        }
    }
}

// MARK: - Enhanced Document Row Component
struct EnhancedDocumentRow: View {
    let document: DocumentItem
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Document icon based on type and source
            Image(systemName: iconForDocument(document))
                .foregroundColor(colorForDocument(document))
                .font(.title3)
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(document.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                HStack {
                    Text(document.fileType)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Text("\(document.content.count) chars")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    if document.source != .imported {
                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        
                        Text(document.source == .scanned ? "Scanned" : "URL")
                            .font(.system(size: 12))
                            .foregroundColor(document.source == .scanned ? .blue : .purple)
                    }
                }
            }
            
            Spacer()
            
            // Navigation indicator
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
                .font(.system(size: 12))
            
            // Always show delete button but make it subtle
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(.secondary)
                    .font(.system(size: 14))
                    .padding(8)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.separator), lineWidth: 0.5)
        )
    }
    
    private func iconForDocument(_ document: DocumentItem) -> String {
        switch document.source {
        case .scanned:
            return "doc.viewfinder"
        case .url:
            return "link"
        case .imported:
            switch document.fileType.lowercased() {
            case "pdf": return "doc.text.fill"
            case "image", "jpg", "png": return "photo.fill"
            case "txt", "md": return "doc.plaintext.fill"
            default: return "doc.fill"
            }
        }
    }
    
    private func colorForDocument(_ document: DocumentItem) -> Color {
        switch document.source {
        case .scanned: return .blue
        case .url: return .purple
        case .imported: return .green
        }
    }
}

// MARK: - Action Button Component
struct ActionButton: View {
    let title: String
    let color: Color
    let icon: String
    
    var body: some View {
        Button(action: {}) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                Text(title)
                    .font(.system(size: 16, weight: .medium))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 25)
                    .fill(color)
                    .shadow(color: color.opacity(0.3), radius: 8, x: 0, y: 4)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Camera View Representable
struct CameraViewRepresentable: UIViewControllerRepresentable {
    let documentManager: DocumentManager
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let imagePickerController = UIImagePickerController()
        imagePickerController.sourceType = .camera
        imagePickerController.delegate = context.coordinator
        imagePickerController.allowsEditing = false
        return imagePickerController
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> CameraCoordinator {
        return CameraCoordinator(self)
    }
    
    class CameraCoordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraViewRepresentable
        
        init(_ parent: CameraViewRepresentable) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            // Image captured successfully - processing temporarily disabled
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }

    }
}

// MARK: - Document Scanner View Representable
struct DocumentScannerViewRepresentable: UIViewControllerRepresentable {
    let documentManager: DocumentManager
    
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scannerViewController = VNDocumentCameraViewController()
        scannerViewController.delegate = context.coordinator
        return scannerViewController
    }
    
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}
    
    func makeCoordinator() -> ScannerCoordinator {
        return ScannerCoordinator(self)
    }
    
    class ScannerCoordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScannerViewRepresentable
        
        init(_ parent: DocumentScannerViewRepresentable) {
            self.parent = parent
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            // Document scanned successfully - processing temporarily disabled
            controller.dismiss(animated: true)
        }
        
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            print("Document scanning failed: \(error.localizedDescription)")
            controller.dismiss(animated: true)
        }

    }
}

// MARK: - Enhanced Document Detail View with Sticky Notes
struct EnhancedDocumentDetailView: View {
    let document: DocumentItem
    @State private var showStickyNote = false
    @State private var stickyNoteText = ""
    @State private var stickyNotes: [StickyNote] = []
    
    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Document Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text(document.name)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        HStack {
                            Label(document.fileType, systemImage: iconForFileType(document.fileType))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Spacer()
                            
                            Text(sourceLabel(for: document.source))
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(sourceColor(for: document.source).opacity(0.2))
                                .foregroundColor(sourceColor(for: document.source))
                                .cornerRadius(8)
                        }
                        
                        Text("Added: \(document.dateAdded, formatter: dateFormatter)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                    
                    // Document Content
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Content")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showStickyNote = true
                                }
                            }) {
                                Label("Add Note", systemImage: "note.text.badge.plus")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        if document.content.isEmpty {
                            Text("No content available")
                                .font(.body)
                                .foregroundColor(.secondary)
                                .italic()
                        } else {
                            Text(document.content)
                                .font(.system(.body, design: .serif))
                                .lineSpacing(4)
                                .foregroundColor(.primary)
                                .textSelection(.enabled)
            .padding()
                        }
            }
            .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                    
                    // Sticky Notes Section
                    if !stickyNotes.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Your Notes")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            ForEach(stickyNotes) { note in
                                StickyNoteCard(note: note) {
                                    stickyNotes.removeAll { $0.id == note.id }
                                }
                            }
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                    }
                    
                    // Document URL (only for web-imported content)
                    if let url = document.url, document.source == .url {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Source URL")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Text(url.absoluteString)
                                .font(.caption)
                                .foregroundColor(.blue)
                                .textSelection(.enabled)
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                    }
                    
                    Spacer()
                }
                .padding()
            }
            
            // Sticky Note Creation Popup
            if showStickyNote {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showStickyNote = false
                        }
                    }
                
                VStack {
                    Spacer()
                    
                    VStack(spacing: 0) {
                        // Sticky note header
                        HStack {
                            Text("Add Note")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showStickyNote = false
                                }
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                                    .font(.system(size: 20))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding()
                        .background(Color.yellow.opacity(0.2))
                        
                        // Text input area
                        VStack(spacing: 12) {
                            TextField("Type your note here...", text: $stickyNoteText, axis: .vertical)
                                .font(.body)
                                .padding()
                                .background(Color(.systemBackground))
                                .cornerRadius(8)
                                .lineLimit(5...10)
                            
                            HStack {
                                Button("Cancel") {
                                    stickyNoteText = ""
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        showStickyNote = false
                                    }
                                }
                                .foregroundColor(.secondary)
                                
                                Spacer()
                                
                                Button("Save Note") {
                                    if !stickyNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        let newNote = StickyNote(
                                            text: stickyNoteText,
                                            createdAt: Date()
                                        )
                                        stickyNotes.append(newNote)
                                        stickyNoteText = ""
                                    }
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        showStickyNote = false
                                    }
                                }
                                .foregroundColor(.blue)
                                .fontWeight(.semibold)
                                .disabled(stickyNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                        .padding()
                    }
                    .background(Color.yellow.opacity(0.1))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.yellow.opacity(0.4), lineWidth: 2)
                    )
                    .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
                    .padding()
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .move(edge: .bottom).combined(with: .opacity)
                    ))
                }
            }
        }
        .navigationTitle("Document Details")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func iconForFileType(_ fileType: String) -> String {
        let lowercasedType = fileType.lowercased()
        switch lowercasedType {
        case let type where type.contains("pdf"): return "doc.text"
        case let type where type.contains("image"): return "photo"
        case "jpg", "png": return "photo"
        case "txt", "md": return "doc.plaintext"
        case let type where type.contains("web"): return "globe"
        case let type where type.contains("camera"): return "camera"
        case let type where type.contains("scanned"): return "doc.viewfinder"
        default: return "doc"
        }
    }
    
    private func sourceLabel(for source: DocumentSource) -> String {
        switch source {
        case .imported: return "Imported"
        case .scanned: return "Scanned"
        case .url: return "Web"
        }
    }
    
    private func sourceColor(for source: DocumentSource) -> Color {
        switch source {
        case .imported: return .green
        case .scanned: return .blue
        case .url: return .purple
        }
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }
}

// MARK: - Sticky Note Data Model
struct StickyNote: Identifiable {
    let id = UUID()
    let text: String
    let createdAt: Date
}

// MARK: - Sticky Note Card Component
struct StickyNoteCard: View {
    let note: StickyNote
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(note.createdAt, formatter: noteTimeFormatter)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                        .font(.caption)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            Text(note.text)
                .font(.system(size: 14))
                .foregroundColor(.primary)
                .textSelection(.enabled)
        }
        .padding(12)
        .background(Color.yellow.opacity(0.1))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.yellow.opacity(0.3), lineWidth: 1)
        )
    }
    
    private var noteTimeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }
}

// MARK: - Document Detail View
struct DocumentDetailView: View {
    let document: DocumentItem
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Document Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(document.name)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    HStack {
                        Label(document.fileType, systemImage: iconForFileType(document.fileType))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text(sourceLabel(for: document.source))
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(sourceColor(for: document.source).opacity(0.2))
                            .foregroundColor(sourceColor(for: document.source))
                            .cornerRadius(8)
                    }
                    
                    Text("Added: \(document.dateAdded, formatter: dateFormatter)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                
                // Document Content
                VStack(alignment: .leading, spacing: 12) {
                    Text("Content")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    if document.content.isEmpty {
                        Text("No content available")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .italic()
                    } else {
                        Text(document.content)
                            .font(.body)
                            .foregroundColor(.primary)
                            .textSelection(.enabled)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                
                // Document URL (only for web-imported content)
                if let url = document.url, document.source == .url {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Source URL")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(url.absoluteString)
                            .font(.caption)
                            .foregroundColor(.blue)
                            .textSelection(.enabled)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                }
                
                Spacer()
            }
            .padding()
        }
        .navigationTitle("Document Details")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func iconForFileType(_ fileType: String) -> String {
        let lowercasedType = fileType.lowercased()
        switch lowercasedType {
        case let type where type.contains("pdf"): return "doc.text"
        case let type where type.contains("image"): return "photo"
        case "jpg", "png": return "photo"
        case "txt", "md": return "doc.plaintext"
        case let type where type.contains("web"): return "globe"
        case let type where type.contains("camera"): return "camera"
        case let type where type.contains("scanned"): return "doc.viewfinder"
        default: return "doc"
        }
    }
    
    private func sourceLabel(for source: DocumentSource) -> String {
        switch source {
        case .imported: return "Imported"
        case .scanned: return "Scanned"
        case .url: return "Web"
        }
    }
    
    private func sourceColor(for source: DocumentSource) -> Color {
        switch source {
        case .imported: return .green
        case .scanned: return .blue
        case .url: return .purple
        }
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }
}

// MARK: - Book Reader View
/*
struct BookReaderView: View {
    let content: String
    @State private var currentPage = 0
    @State private var fontSize: CGFloat = 16
    @State private var lineSpacing: CGFloat = 6
    private var pages: [String] {
        let wordsPerPage = 300
        let words = content.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        
        var pageArray: [String] = []
        var currentPageWords: [String] = []
        
        for word in words {
            currentPageWords.append(word)
            
            if currentPageWords.count >= wordsPerPage {
                pageArray.append(currentPageWords.joined(separator: " "))
                currentPageWords = []
            }
        }
        
        // Add remaining words as the last page
        if !currentPageWords.isEmpty {
            pageArray.append(currentPageWords.joined(separator: " "))
        }
        
        return pageArray.isEmpty ? [content] : pageArray
    }
    
    private var isLandscape: Bool {
        UIDevice.current.orientation.isLandscape
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Book reader controls
            HStack {
                // Font size controls
                HStack(spacing: 8) {
                    Button(action: {
                        if fontSize > 12 {
                            fontSize -= 2
                        }
                    }) {
                        Image(systemName: "textformat.size.smaller")
                            .foregroundColor(.primary)
                            .font(.caption)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Text("\(Int(fontSize))pt")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(width: 30)
                    
                    Button(action: {
                        if fontSize < 24 {
                            fontSize += 2
                        }
                    }) {
                        Image(systemName: "textformat.size.larger")
                            .foregroundColor(.primary)
                            .font(.caption)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                Spacer()
                
                // Page indicator
                if pages.count > 1 {
                    Text("Page \(currentPage + 1) of \(pages.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Line spacing controls
                HStack(spacing: 8) {
                    Button(action: {
                        if lineSpacing > 2 {
                            lineSpacing -= 2
                        }
                    }) {
                        Image(systemName: "line.horizontal.3.decrease")
                            .foregroundColor(.primary)
                            .font(.caption)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Button(action: {
                        if lineSpacing < 12 {
                            lineSpacing += 2
                        }
                    }) {
                        Image(systemName: "line.horizontal.3")
                            .foregroundColor(.primary)
                            .font(.caption)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.tertiarySystemBackground))
            .cornerRadius(8)
            
            // Book content area
            GeometryReader { geometry in
                if isLandscape && pages.count > 1 {
                    // Two-page spread for landscape
                    HStack(spacing: 16) {
                        // Left page
                        BookPageView(
                            content: pages[currentPage],
                            fontSize: fontSize,
                            lineSpacing: lineSpacing,
                            pageNumber: currentPage + 1,
                            isLeftPage: true
                        )
                        
                        // Right page (if available)
                        if currentPage + 1 < pages.count {
                            BookPageView(
                                content: pages[currentPage + 1],
                                fontSize: fontSize,
                                lineSpacing: lineSpacing,
                                pageNumber: currentPage + 2,
                                isLeftPage: false
                            )
                        } else {
                            // Empty right page
                            BookPageView(
                                content: "",
                                fontSize: fontSize,
                                lineSpacing: lineSpacing,
                                pageNumber: nil,
                                isLeftPage: false
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                } else {
                    // Single page for portrait or single page documents
                    BookPageView(
                        content: pages.isEmpty ? "" : pages[currentPage],
                        fontSize: fontSize,
                        lineSpacing: lineSpacing,
                        pageNumber: pages.isEmpty ? nil : currentPage + 1,
                        isLeftPage: false
                    )
                    .padding(.horizontal, 20)
            }
            
            // Page navigation
            if pages.count > 1 {
                HStack {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if isLandscape {
                                // In landscape, move by 2 pages (spread)
                                currentPage = currentPage >= 2 ? currentPage - 2 : max(0, pages.count - 2)
                            } else {
                                // In portrait, move by 1 page
                                currentPage = currentPage > 0 ? currentPage - 1 : pages.count - 1
                            }
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text(isLandscape ? "Previous Spread" : "Previous")
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(6)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Spacer()
                    
                    // Page indicator with spread awareness
                    if isLandscape {
                        let rightPageNum = min(currentPage + 2, pages.count)
                        Text("Pages \(currentPage + 1)-\(rightPageNum) of \(pages.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("Page \(currentPage + 1) of \(pages.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if isLandscape {
                                // In landscape, move by 2 pages (spread)
                                currentPage = currentPage + 2 < pages.count ? currentPage + 2 : 0
                            } else {
                                // In portrait, move by 1 page
                                currentPage = currentPage < pages.count - 1 ? currentPage + 1 : 0
                            }
                        }
                    }) {
                        HStack(spacing: 4) {
                            Text(isLandscape ? "Next Spread" : "Next")
                            Image(systemName: "chevron.right")
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(6)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .gesture(
            DragGesture()
                .onEnded { value in
                    let threshold: CGFloat = 100
                    
                    if pages.count > 1 {
                        if value.translation.width > threshold {
                            // Swipe right - previous page (with looping)
                            withAnimation(.easeInOut(duration: 0.3)) {
                                if isLandscape {
                                    currentPage = currentPage >= 2 ? currentPage - 2 : max(0, pages.count - 2)
                                } else {
                                    currentPage = currentPage > 0 ? currentPage - 1 : pages.count - 1
                                }
                            }
                        } else if value.translation.width < -threshold {
                            // Swipe left - next page (with looping)
                            withAnimation(.easeInOut(duration: 0.3)) {
                                if isLandscape {
                                    currentPage = currentPage + 2 < pages.count ? currentPage + 2 : 0
                                } else {
                                    currentPage = currentPage < pages.count - 1 ? currentPage + 1 : 0
                                }
                            }
                        }
                    }
                }
        )
    }
}

// MARK: - Book Page View Component
struct BookPageView: View {
    let content: String
    let fontSize: CGFloat
    let lineSpacing: CGFloat
    let pageNumber: Int?
    let isLeftPage: Bool
    
    var body: some View {
        ZStack {
            // Page background
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.1), radius: 4, x: isLeftPage ? -2 : 2, y: 2)
            
            VStack(spacing: 0) {
                if content.isEmpty {
                    // Empty page
                    VStack {
                        Spacer()
                        if pageNumber == nil {
                            Text("End of Document")
                                .font(.system(size: fontSize * 0.8, weight: .light, design: .serif))
                                .foregroundColor(.secondary)
                                .italic()
                        }
                        Spacer()
                    }
                } else {
                    // Page content
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(content)
                                .font(.system(size: fontSize, weight: .regular, design: .serif))
                                .lineSpacing(lineSpacing)
                                .foregroundColor(.primary)
                                .textSelection(.enabled)
                                .multilineTextAlignment(.leading)
                                .padding(.horizontal, 24)
                                .padding(.top, 32)
                                .padding(.bottom, 16)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    // Page number at bottom
                    if let pageNumber = pageNumber {
                        HStack {
                            if isLeftPage {
                                Text("\(pageNumber)")
                                    .font(.system(size: 12, weight: .light, design: .serif))
                                    .foregroundColor(.secondary)
                                Spacer()
                            } else {
                                Spacer()
                                Text("\(pageNumber)")
                                    .font(.system(size: 12, weight: .light, design: .serif))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
*/

#Preview {
    ContentView()
        .preferredColorScheme(.dark)
}
