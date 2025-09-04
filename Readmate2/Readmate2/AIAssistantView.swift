//
//  AIAssistantView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 8/27/25.
//

import SwiftUI

struct AIAssistantView: View {
    @State private var messages: [ChatMessage] = []
    @State private var inputText: String = ""
    @State private var isProcessing: Bool = false
    @State private var selectedDocument: Document?
    @State private var showDocumentPicker: Bool = false
    
    var body: some View {
        NavigationView {
            VStack {
                // Document selection header
                HStack {
                    Text(selectedDocument?.title ?? "Select a document")
                        .font(.headline)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Button(action: {
                        showDocumentPicker.toggle()
                    }) {
                        Image(systemName: "doc.text.magnifyingglass")
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(8)
                .padding(.horizontal)
                
                // Chat messages
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(messages) { message in
                                ChatMessageView(message: message)
                                    .id(message.id)
                            }
                            
                            if isProcessing {
                                ThinkingIndicator()
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages) {
                        scrollToBottom(proxy: proxy)
                    }
                }
                
                // Input area
                HStack {
                    TextField("Ask a question about the document...", text: $inputText)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .disabled(selectedDocument == nil || isProcessing)
                    
                    Button(action: sendMessage) {
                        Image(systemName: "paperplane.fill")
                            .foregroundColor(.blue)
                    }
                    .disabled(inputText.isEmpty || selectedDocument == nil || isProcessing)
                }
                .padding()
            }
            .navigationTitle("AI Assistant")
            .sheet(isPresented: $showDocumentPicker) {
                DocumentPickerView(selectedDocument: $selectedDocument)
            }
            .onChange(of: selectedDocument) {
                if let document = selectedDocument {
                    addSystemMessage("Now analyzing: \(document.title)\nYou can ask questions about this document.")
                }
            }
        }
    }
    
    private func sendMessage() {
        guard let document = selectedDocument, !inputText.isEmpty else { return }
        
        let userMessage = ChatMessage(
            id: UUID(),
            content: inputText,
            role: .user,
            timestamp: Date()
        )
        
        messages.append(userMessage)
        inputText = ""
        isProcessing = true
        
        // Call OpenAI API
        Task {
            do {
                let response = try await OpenAIService.shared.askQuestion(
                    question: userMessage.content,
                    documentContext: await getDocumentContext(for: document)
                )
                
                await MainActor.run {
                    let assistantMessage = ChatMessage(
                        id: UUID(),
                        content: response,
                        role: .assistant,
                        timestamp: Date()
                    )
                    messages.append(assistantMessage)
                    isProcessing = false
                }
            } catch {
                await MainActor.run {
                    let errorMessage = ChatMessage(
                        id: UUID(),
                        content: "Sorry, I encountered an error: \(error.localizedDescription)",
                        role: .system,
                        timestamp: Date()
                    )
                    messages.append(errorMessage)
                    isProcessing = false
                }
            }
        }
    }
    
    private func getDocumentContext(for document: Document) async -> String {
        // This would extract text from the document for context
        // For now, return a placeholder - in real implementation, this would:
        // 1. Extract text from PDF/EPUB using appropriate libraries
        // 2. Use embeddings stored in Pinecone for relevant context retrieval
        // 3. Return the most relevant document sections
        
        return "Document: \(document.title)\nThis is sample context extracted from the document. In a real implementation, this would contain the actual document content relevant to the user's question."
    }
    
    private func addSystemMessage(_ content: String) {
        let systemMessage = ChatMessage(
            id: UUID(),
            content: content,
            role: .system,
            timestamp: Date()
        )
        messages.append(systemMessage)
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy) {
        if let lastMessage = messages.last {
            proxy.scrollTo(lastMessage.id, anchor: .bottom)
        }
    }
}

struct ChatMessageView: View {
    let message: ChatMessage
    
    var body: some View {
        HStack {
            if message.role == .user {
                Spacer()
            }
            
            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .padding(12)
                    .background(message.role == .user ? Color.blue : Color.gray.opacity(0.2))
                    .foregroundColor(message.role == .user ? .white : .primary)
                    .cornerRadius(16)
                
                Text(message.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            if message.role != .user {
                Spacer()
            }
        }
    }
}

struct ThinkingIndicator: View {
    @State private var dots: String = ""
    
    var body: some View {
        HStack {
            Text("Thinking\(dots)")
                .foregroundColor(.secondary)
                .padding(12)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(16)
            Spacer()
        }
        .onAppear {
            startAnimation()
        }
        .onDisappear {
            dots = ""
        }
    }
    
    private func startAnimation() {
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { timer in
            if dots.count < 3 {
                dots += "."
            } else {
                dots = ""
            }
        }
    }
}

struct DocumentPickerView: View {
    @Binding var selectedDocument: Document?
    @Environment(\.dismiss) var dismiss
    @State private var documents: [Document] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showError = false
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Loading documents...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if documents.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        
                        Text("No Documents Available")
                            .font(.headline)
                        
                        Text("Upload some documents to use with the AI Assistant")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding()
                } else {
                    List(documents) { document in
                        Button(action: {
                            selectedDocument = document
                            dismiss()
                        }) {
                            HStack {
                                Image(systemName: documentIcon(for: document.type))
                                    .foregroundColor(.blue)
                                Text(document.title)
                                Spacer()
                                Text(document.createdAt, style: .date)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Select Document")
            .navigationBarItems(trailing: Button("Cancel") { dismiss() })
            .alert("Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "Unknown error occurred")
            }
            .onAppear {
                loadDocuments()
            }
        }
    }
    
    private func loadDocuments() {
        isLoading = true
        
        Task {
            do {
                let documents = try await NetworkService.shared.getDocuments(page: 1, limit: 50, search: "")
                await MainActor.run {
                    self.documents = documents
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.showError = true
                    self.isLoading = false
                }
            }
        }
    }

    
    private func documentIcon(for type: DocumentType) -> String {
        switch type {
        case .pdf: return "doc.text"
        case .epub: return "book"
        case .text: return "doc"
        case .image: return "photo"
        }
    }
}

// Data models
struct ChatMessage: Identifiable, Equatable {
    let id: UUID
    let content: String
    let role: MessageRole
    let timestamp: Date
    
    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id &&
        lhs.content == rhs.content &&
        lhs.role == rhs.role &&
        lhs.timestamp == rhs.timestamp
    }
}

enum MessageRole: Equatable {
    case user, assistant, system
}

// OpenAI Service
class OpenAIService {
    static let shared = OpenAIService()
    private let apiKey: String
    
    private init() {
        // Load API key from environment variable or configuration
        // In a real app, you should use a secure method like Keychain Services
        // or environment variables for production
        self.apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"] ?? ""
    }
    
    func askQuestion(question: String, documentContext: String) async throws -> String {
        guard !apiKey.isEmpty else {
            throw NSError(domain: "OpenAIService", code: 401, userInfo: [NSLocalizedDescriptionKey: "OpenAI API key not configured"])
        }
        
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let systemPrompt = """
        You are an AI assistant that helps users understand documents.
        You will be provided with context from a document and a user's question.
        Answer the question based ONLY on the provided document context.
        If the answer cannot be found in the context, say "I couldn't find information about this in the document."
        Be concise and helpful.
        """
        
        let messages = [
            ["role": "system", "content": systemPrompt],
            ["role": "user", "content": "Document Context:\n\(documentContext)\n\nQuestion: \(question)"]
        ]
        
        let requestBody: [String: Any] = [
            "model": "gpt-3.5-turbo",
            "messages": messages,
            "max_tokens": 500,
            "temperature": 0.7
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NSError(domain: "OpenAIService", code: 0, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
        }
        
        guard httpResponse.statusCode == 200 else {
            let errorMessage = try? JSONDecoder().decode(OpenAIError.self, from: data)
            throw NSError(domain: "OpenAIService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorMessage?.error.message ?? "API request failed"])
        }
        
        let completionResponse = try JSONDecoder().decode(OpenAICompletionResponse.self, from: data)
        guard let answer = completionResponse.choices.first?.message.content else {
            throw NSError(domain: "OpenAIService", code: 0, userInfo: [NSLocalizedDescriptionKey: "No response from AI"])
        }
        
        return answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// Response models for OpenAI API
struct OpenAICompletionResponse: Codable {
    let id: String
    let object: String
    let created: Int
    let model: String
    let choices: [Choice]
    let usage: Usage
    
    struct Choice: Codable {
        let index: Int
        let message: Message
        let finishReason: String
        
        enum CodingKeys: String, CodingKey {
            case index, message
            case finishReason = "finish_reason"
        }
    }
    
    struct Message: Codable {
        let role: String
        let content: String
    }
    
    struct Usage: Codable {
        let promptTokens: Int
        let completionTokens: Int
        let totalTokens: Int
        
        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
            case totalTokens = "total_tokens"
        }
    }
}

struct OpenAIError: Codable {
    let error: ErrorDetail
    
    struct ErrorDetail: Codable {
        let message: String
        let type: String
        let code: String?
    }
}

#Preview {
    AIAssistantView()
}