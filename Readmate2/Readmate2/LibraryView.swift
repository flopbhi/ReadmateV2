//
//  LibraryView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 9/2/25.
//

import SwiftUI

struct LibraryView: View {
    @State private var documents: [Document] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showError = false
    @State private var searchText = ""
    @State private var currentPage = 1
    @State private var totalPages = 1
    @State private var showDocumentPicker = false
    @State private var selectedDocument: Document?
    @State private var showDocumentReader = false
    
    var body: some View {
        NavigationView {
            VStack {
                // Search bar
                SearchBar(text: $searchText, onSearch: searchDocuments)
                    .padding(.horizontal)
                
                if isLoading {
                    ProgressView("Loading documents...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if documents.isEmpty {
                    EmptyLibraryView(onImport: { showDocumentPicker = true })
                } else {
                    DocumentListView(
                        documents: documents,
                        onSelect: { document in
                            selectedDocument = document
                            showDocumentReader = true
                        },
                        onDelete: deleteDocument
                    )
                    
                    // Pagination controls
                    if totalPages > 1 {
                        PaginationView(
                            currentPage: currentPage,
                            totalPages: totalPages,
                            onPageChange: { page in
                                currentPage = page
                                loadDocuments(page: page, search: searchText)
                            }
                        )
                        .padding()
                    }
                }
            }
            .navigationTitle("Library")
            .navigationBarItems(trailing: Button(action: { showDocumentPicker = true }) {
                Image(systemName: "plus")
            })
            .sheet(isPresented: $showDocumentPicker) {
                DocumentImportView(onDocumentImported: {
                    loadDocuments()
                })
            }
            .fullScreenCover(isPresented: $showDocumentReader) {
                if let document = selectedDocument {
                    NavigationView {
                        DocumentReaderView(document: document)
                            .navigationBarItems(trailing: Button("Done") {
                                showDocumentReader = false
                            })
                    }
                }
            }
            .alert("Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "Unknown error occurred")
            }
            .onAppear {
                loadDocuments()
            }
            .refreshable {
                await refreshDocuments()
            }
        }
    }
    
    private func loadDocuments(page: Int = 1, search: String = "") {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let documents = try await NetworkService.shared.getDocuments(page: page, limit: 20, search: search)
                _ = await MainActor.run {
                    self.documents = documents
                    self.currentPage = page
                    self.totalPages = max(1, (documents.count + 19) / 20) // Estimate pages
                    self.isLoading = false
                }
            } catch {
                _ = await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.showError = true
                    self.isLoading = false
                }
            }
        }
    }
    
    private func searchDocuments() {
        currentPage = 1
        loadDocuments(page: 1, search: searchText)
    }
    
    private func refreshDocuments() async {
        do {
            let documents = try await NetworkService.shared.getDocuments(page: currentPage, limit: 20, search: searchText)
            _ = await MainActor.run {
                self.documents = documents
                self.currentPage = currentPage
                self.totalPages = max(1, (documents.count + 19) / 20) // Estimate pages
            }
        } catch {
            _ = await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.showError = true
            }
        }
    }
    
    private func deleteDocument(at offsets: IndexSet) {
        guard let index = offsets.first else { return }
        let document = documents[index]
        
        Task {
            do {
                _ = try await NetworkService.shared.deleteDocument(id: document.id.uuidString)
                _ = await MainActor.run {
                    documents.remove(at: index)
                }
            } catch {
                _ = await MainActor.run {
                    errorMessage = "Failed to delete document: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }
}

// MARK: - Subviews

struct SearchBar: View {
    @Binding var text: String
    var onSearch: () -> Void
    
    var body: some View {
        HStack {
            TextField("Search documents...", text: $text, onCommit: onSearch)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .overlay(
                    HStack {
                        Spacer()
                        if !text.isEmpty {
                            Button(action: {
                                text = ""
                                onSearch()
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                        .padding(.trailing, 8)
                )
            
            Button(action: onSearch) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.blue)
            }
        }
    }
}

struct EmptyLibraryView: View {
    var onImport: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "books.vertical")
                .font(.system(size: 60))
                .foregroundColor(.green)
            
            Text("Your Library is Empty")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Start by importing your first document or scanning a new one")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button(action: onImport) {
                Text("Import Document")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.green)
                    .cornerRadius(10)
            }
            .padding(.horizontal)
        }
        .padding()
    }
}

struct DocumentListView: View {
    let documents: [Document]
    let onSelect: (Document) -> Void
    let onDelete: (IndexSet) -> Void
    
    var body: some View {
        List {
            ForEach(documents) { document in
                LibraryDocumentRow(document: document)
                    .onTapGesture {
                        onSelect(document)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            if let index = documents.firstIndex(where: { $0.id == document.id }) {
                                onDelete(IndexSet(integer: index))
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(PlainListStyle())
    }
}

struct LibraryDocumentRow: View {
    let document: Document
    
    var body: some View {
        HStack {
            Image(systemName: documentIcon(for: document.type))
                .foregroundColor(.blue)
                .frame(width: 40, height: 40)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(document.title)
                    .font(.headline)
                    .lineLimit(1)
                
                Text("\(document.fileSize) • \(document.pageCount) pages")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(document.createdAt, style: .date)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if document.isSearchable {
                Image(systemName: "text.magnifyingglass")
                    .foregroundColor(.green)
                    .font(.caption)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func documentIcon(for type: DocumentType) -> String {
        switch type {
        case .pdf: return "doc.text"
        case .epub: return "book"
        case .text: return "doc.plaintext"
        case .image: return "photo"
        }
    }
}

struct PaginationView: View {
    let currentPage: Int
    let totalPages: Int
    let onPageChange: (Int) -> Void
    
    var body: some View {
        HStack {
            Button(action: { onPageChange(currentPage - 1) }) {
                Image(systemName: "chevron.left")
            }
            .disabled(currentPage <= 1)
            
            Text("Page \(currentPage) of \(totalPages)")
                .font(.caption)
            
            Button(action: { onPageChange(currentPage + 1) }) {
                Image(systemName: "chevron.right")
            }
            .disabled(currentPage >= totalPages)
        }
    }
}

struct DocumentImportView: View {
    var onDocumentImported: () -> Void
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Import Document")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Choose how you want to import a document")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                VStack(spacing: 15) {
                    // Placeholder for actual import options
                    Button("From Files") {
                        // Implement file import
                    }
                    .buttonStyle(.bordered)
                    
                    Button("From Photos") {
                        // Implement photo import
                    }
                    .buttonStyle(.bordered)
                    
                    Button("Scan Document") {
                        // Implement scan redirect
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
            }
            .padding()
            .navigationBarItems(trailing: Button("Cancel") { dismiss() })
        }
    }
}

#Preview {
    LibraryView()
}