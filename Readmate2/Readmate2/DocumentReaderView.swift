//
//  DocumentReaderView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 8/27/25.
//

import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import CoreData
import UIKit

struct DocumentReaderView: View {
    let document: Document
    @State private var pdfDocument: PDFDocument?
    @State private var currentPage: Int = 0
    @State private var totalPages: Int = 0
    @State private var showAnnotations = false
    @State private var annotations: [Annotation] = []
    @State private var showAnnotationToolbar = false
    @State private var selectedAnnotationType: AnnotationType = .highlight
    @State private var annotationColor: Color = .yellow
    
    var body: some View {
        VStack {
            // PDF Viewer
            PDFKitView(pdfDocument: $pdfDocument, currentPage: $currentPage, annotations: $annotations)
                .edgesIgnoringSafeArea(.all)
            
            // Page navigation and controls
            HStack {
                Button(action: previousPage) {
                    Image(systemName: "chevron.left")
                        .padding()
                }
                .disabled(currentPage <= 0)
                
                Text("Page \(currentPage + 1) of \(totalPages)")
                    .font(.subheadline)
                
                Button(action: nextPage) {
                    Image(systemName: "chevron.right")
                        .padding()
                }
                .disabled(currentPage >= totalPages - 1)
                
                Spacer()
                
                // Annotation toggle
                Button(action: { showAnnotationToolbar.toggle() }) {
                    Image(systemName: "highlighter")
                        .padding()
                        .foregroundColor(showAnnotationToolbar ? .blue : .primary)
                }
            }
            .padding(.horizontal)
            
            // Annotation toolbar
            if showAnnotationToolbar {
                AnnotationToolbar(
                    selectedType: $selectedAnnotationType,
                    annotationColor: $annotationColor,
                    onAddAnnotation: addAnnotation
                )
                .transition(.move(edge: .bottom))
            }
        }
        .navigationTitle(document.title)
        .navigationBarItems(trailing: 
            Button(action: { showAnnotations.toggle() }) {
                Image(systemName: "list.bullet")
            }
        )
        .sheet(isPresented: $showAnnotations) {
            AnnotationsListView(annotations: annotations)
        }
        .onAppear {
            loadDocument()
        }
    }
    
    private func loadDocument() {
        if let url = document.fileURL {
            pdfDocument = PDFDocument(url: url)
            totalPages = pdfDocument?.pageCount ?? 0
            // Load saved annotations
            loadAnnotations()
        }
    }
    
    private func previousPage() {
        if currentPage > 0 {
            currentPage -= 1
        }
    }
    
    private func nextPage() {
        if currentPage < totalPages - 1 {
            currentPage += 1
        }
    }
    
    private func addAnnotation() {
        // This would be connected to the PDFKitView's annotation handling
        // For now, create a sample annotation
        let newAnnotation = Annotation(
            id: UUID(),
            type: selectedAnnotationType,
            color: annotationColor,
            page: currentPage,
            text: "Sample annotation",
            createdAt: Date()
        )
        annotations.append(newAnnotation)
        saveAnnotations()
    }
    
    private func saveAnnotations() {
        // Save annotations to UserDefaults using document id as key
        let key = "annotations_\(document.id.uuidString)"
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(annotations)
            UserDefaults.standard.set(data, forKey: key)
            print("Saved \(annotations.count) annotations for document: \(document.title)")
        } catch {
            print("Failed to save annotations: \(error.localizedDescription)")
        }
    }
    
    private func loadAnnotations() {
        // Load annotations from UserDefaults using document id as key
        let key = "annotations_\(document.id.uuidString)"
        guard let data = UserDefaults.standard.data(forKey: key) else {
            annotations = []
            return
        }
        
        do {
            let decoder = JSONDecoder()
            annotations = try decoder.decode([Annotation].self, from: data)
            print("Loaded \(annotations.count) annotations for document: \(document.title)")
        } catch {
            print("Failed to load annotations: \(error.localizedDescription)")
            annotations = []
        }
    }
}

struct PDFKitView: UIViewRepresentable {
    @Binding var pdfDocument: PDFDocument?
    @Binding var currentPage: Int
    @Binding var annotations: [Annotation]
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.usePageViewController(true)
        
        // Set delegate for handling annotations
        pdfView.delegate = context.coordinator
        
        return pdfView
    }
    
    func updateUIView(_ pdfView: PDFView, context: Context) {
        if pdfView.document != pdfDocument {
            pdfView.document = pdfDocument
        }
        
        // Navigate to current page
        if let document = pdfDocument, currentPage < document.pageCount {
            if let page = document.page(at: currentPage) {
                pdfView.go(to: page)
            }
        }
        
        // Update annotations (this would be more complex in a real implementation)
        // For now, we're just binding the annotations array
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, PDFViewDelegate {
        var parent: PDFKitView
        
        init(_ parent: PDFKitView) {
            self.parent = parent
        }
        
        // Handle PDF view delegate methods for annotations
        func pdfViewWillClick(onLink sender: PDFView, with url: URL) {
            // Handle link clicks
        }
    }
}

struct AnnotationToolbar: View {
    @Binding var selectedType: AnnotationType
    @Binding var annotationColor: Color
    var onAddAnnotation: () -> Void
    
    var body: some View {
        HStack(spacing: 20) {
            // Annotation type selection
            Picker("Annotation Type", selection: $selectedType) {
                ForEach(AnnotationType.allCases, id: \.self) { type in
                    Text(type.rawValue.capitalized)
                        .tag(type)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            
            // Color selection (for highlight type)
            if selectedType == .highlight {
                ColorPicker("", selection: $annotationColor)
                    .labelsHidden()
            }
            
            // Add annotation button
            Button(action: onAddAnnotation) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(10)
        .shadow(radius: 5)
        .padding()
    }
}

struct AnnotationsListView: View {
    let annotations: [Annotation]
    
    var body: some View {
        NavigationView {
            List(annotations) { annotation in
                VStack(alignment: .leading) {
                    HStack {
                        Circle()
                            .fill(annotation.color)
                            .frame(width: 12, height: 12)
                        Text(annotation.type.rawValue.capitalized)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text(annotation.text)
                    Text("Page \(annotation.page + 1)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Annotations")
            .navigationBarItems(trailing: Button("Done") {})
        }
    }
}

// Data models
struct Document: Identifiable, Equatable, Codable {
    let id: UUID
    let title: String
    let fileName: String
    let fileType: String
    let fileSize: String
    let pageCount: Int
    let isSearchable: Bool
    let cloudStorageUrl: String?
    let createdAt: Date
    
    // Computed property for file URL
    var fileURL: URL? {
        if let cloudUrl = cloudStorageUrl {
            return URL(string: cloudUrl)
        }
        return nil
    }
    
    // Computed property for DocumentType
    var type: DocumentType {
        switch fileType.lowercased() {
        case "pdf": return .pdf
        case "epub": return .epub
        case "txt", "doc", "docx": return .text
        case "jpg", "jpeg", "png", "heic": return .image
        default: return .pdf
        }
    }
    
    static func == (lhs: Document, rhs: Document) -> Bool {
        lhs.id == rhs.id
    }
    
    enum CodingKeys: String, CodingKey {
        case id, title, fileName = "file_name", fileType = "file_type"
        case fileSize = "file_size", pageCount = "page_count"
        case isSearchable = "is_searchable", cloudStorageUrl = "cloud_storage_url"
        case createdAt = "created_at"
    }
}

enum DocumentType {
    case pdf, epub, text, image
}

struct Annotation: Identifiable, Codable {
    let id: UUID
    let type: AnnotationType
    let colorHex: String
    let page: Int
    let text: String
    let createdAt: Date
    
    // Computed property for Color from hex
    var color: Color {
        return Color(hex: colorHex) ?? .yellow
    }
    
    init(id: UUID, type: AnnotationType, color: Color, page: Int, text: String, createdAt: Date) {
        self.id = id
        self.type = type
        self.colorHex = color.toHex() ?? "#FFFF00"
        self.page = page
        self.text = text
        self.createdAt = createdAt
    }
    
    enum CodingKeys: String, CodingKey {
        case id, type, colorHex, page, text, createdAt
    }
}

// Color extension for hex conversion
extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else {
            return nil
        }
        
        let red = Double((rgb & 0xFF0000) >> 16) / 255.0
        let green = Double((rgb & 0x00FF00) >> 8) / 255.0
        let blue = Double(rgb & 0x0000FF) / 255.0
        
        self.init(red: red, green: green, blue: blue)
    }
    
    func toHex() -> String? {
        guard let components = UIColor(self).cgColor.components else {
            return nil
        }
        
        let red = components[0]
        let green = components[1]
        let blue = components[2]
        
        return String(
            format: "#%02lX%02lX%02lX",
            lroundf(Float(red) * 255),
            lroundf(Float(green) * 255),
            lroundf(Float(blue) * 255)
        )
    }
}

enum AnnotationType: String, CaseIterable, Codable {
    case highlight, note, underline, bookmark
}

#Preview {
    DocumentReaderView(document: Document(
        id: UUID(),
        title: "Sample Document",
        fileName: "sample.pdf",
        fileType: "pdf",
        fileSize: "2.5 MB",
        pageCount: 10,
        isSearchable: true,
        cloudStorageUrl: nil,
        createdAt: Date()
    ))
}