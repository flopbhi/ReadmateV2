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
import NaturalLanguage
import Foundation

// MARK: - Enhanced Data Models
struct DocumentItem: Identifiable {
    let id = UUID()
    let name: String
    let fileType: String
    let content: String
    let url: URL?
    let localFilePath: URL?
    let dateAdded: Date
    let source: DocumentSource
    
    init(name: String, fileType: String = "Unknown", content: String = "", url: URL? = nil, localFilePath: URL? = nil, source: DocumentSource = .imported) {
        self.name = name
        self.fileType = fileType
        self.content = content
        self.url = url
        self.localFilePath = localFilePath
        self.dateAdded = Date()
        self.source = source
    }
}

enum DocumentSource {
    case imported, scanned, url
}

// MARK: - File Management Utility
class DocumentFileManager: ObservableObject {
    static let shared = DocumentFileManager()
    
    private let documentsDirectory: URL
    
    private init() {
        let documentsPath = Foundation.FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.documentsDirectory = documentsPath.appendingPathComponent("ImportedDocuments")
        
        // Create the directory if it doesn't exist
        try? Foundation.FileManager.default.createDirectory(at: self.documentsDirectory, withIntermediateDirectories: true)
    }
    
    func copyFile(from sourceURL: URL, withName fileName: String) -> URL? {
        let destinationURL = documentsDirectory.appendingPathComponent(fileName)
        
        do {
            // Remove existing file if it exists
            if Foundation.FileManager.default.fileExists(atPath: destinationURL.path) {
                try Foundation.FileManager.default.removeItem(at: destinationURL)
            }
            
            // Copy the file
            try Foundation.FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            return destinationURL
        } catch {
            print("Error copying file: \(error)")
            return nil
        }
    }
    
    func getFileContent(from url: URL) -> String {
        do {
            let data = try Data(contentsOf: url)
            var rawContent = ""
            
            // Try to extract text based on file type
            if url.pathExtension.lowercased() == "pdf" {
                rawContent = extractTextFromPDF(data: data)
            } else if url.pathExtension.lowercased() == "rtf" {
                rawContent = extractTextFromRTF(data: data)
            } else if url.pathExtension.lowercased() == "json" {
                rawContent = extractTextFromJSON(data: data)
            } else if ["html", "htm"].contains(url.pathExtension.lowercased()) {
                rawContent = extractTextFromHTML(data: data)
            } else if ["xml", "plist"].contains(url.pathExtension.lowercased()) {
                rawContent = extractTextFromXML(data: data)
            } else if ["swift", "js", "py", "java", "cpp", "c", "h", "m", "mm", "cs", "php", "rb", "go", "rs", "kt", "scala", "sh", "bash", "zsh", "fish", "ps1", "bat", "cmd"].contains(url.pathExtension.lowercased()) {
                rawContent = extractTextFromCode(data: data)
            } else if ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif"].contains(url.pathExtension.lowercased()) {
                rawContent = extractTextFromImage(data: data)
            } else {
                // Try to read as plain text
                if let text = String(data: data, encoding: .utf8) {
                    rawContent = text
                } else {
                    return "Binary file - content not readable as text"
                }
            }
            
            // Clean the extracted text using ML techniques
            let cleanedContent = TextCleaner.shared.cleanText(rawContent)
            
            // Assess text quality and add quality indicator if needed
            let quality = TextCleaner.shared.assessTextQuality(cleanedContent)
            if quality.score < 70 {
                return "⚠️ Text quality: \(Int(quality.score))%\n\n\(cleanedContent)\n\nIssues detected: \(quality.issues.joined(separator: ", "))"
            }
            
            return cleanedContent
        } catch {
            return "Error reading file: \(error.localizedDescription)"
        }
    }
    
    private func extractTextFromPDF(data: Data) -> String {
        guard let pdfDocument = PDFDocument(data: data) else {
            return "Could not read PDF content"
        }
        
        var fullText = ""
        for pageIndex in 0..<pdfDocument.pageCount {
            if let page = pdfDocument.page(at: pageIndex) {
                fullText += page.string ?? ""
                if pageIndex < pdfDocument.pageCount - 1 {
                    fullText += "\n\n"
                }
            }
        }
        
        return fullText.isEmpty ? "No text content found in PDF" : fullText
    }
    
    private func extractTextFromRTF(data: Data) -> String {
        do {
            let attributedString = try NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
            return attributedString.string
        } catch {
            return "Could not read RTF content: \(error.localizedDescription)"
        }
    }
    
    private func extractTextFromJSON(data: Data) -> String {
        do {
            let jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
            let prettyData = try JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys])
            return String(data: prettyData, encoding: .utf8) ?? "Could not format JSON"
        } catch {
            return "Could not read JSON content: \(error.localizedDescription)"
        }
    }
    
    private func extractTextFromHTML(data: Data) -> String {
        guard let htmlString = String(data: data, encoding: .utf8) else {
            return "Could not read HTML content"
        }
        
        // Simple HTML tag removal (for basic text extraction)
        let htmlTagPattern = "<[^>]+>"
        let text = htmlString.replacingOccurrences(of: htmlTagPattern, with: "", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func extractTextFromXML(data: Data) -> String {
        guard let xmlString = String(data: data, encoding: .utf8) else {
            return "Could not read XML content"
        }
        
        // Simple XML tag removal (for basic text extraction)
        let xmlTagPattern = "<[^>]+>"
        let text = xmlString.replacingOccurrences(of: xmlTagPattern, with: "", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func extractTextFromCode(data: Data) -> String {
        guard let codeString = String(data: data, encoding: .utf8) else {
            return "Could not read code file content"
        }
        return codeString
    }
    
    private func extractTextFromImage(data: Data) -> String {
        guard let image = UIImage(data: data) else {
            return "Could not load image for text extraction"
        }
        
        guard let cgImage = image.cgImage else {
            return "Could not process image for text extraction"
        }
        
        // Create multiple OCR requests with different configurations for better accuracy
        let accurateRequest = VNRecognizeTextRequest { request, error in
            if let error = error {
                print("OCR Error: \(error.localizedDescription)")
            }
        }
        
        accurateRequest.recognitionLevel = .accurate
        accurateRequest.recognitionLanguages = ["en"]
        accurateRequest.usesLanguageCorrection = true
        accurateRequest.automaticallyDetectsLanguage = true
        
        // Create a fast request as backup
        let fastRequest = VNRecognizeTextRequest { request, error in
            if let error = error {
                print("Fast OCR Error: \(error.localizedDescription)")
            }
        }
        
        fastRequest.recognitionLevel = .fast
        fastRequest.recognitionLanguages = ["en"]
        fastRequest.usesLanguageCorrection = false
        
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        
        do {
            // Try accurate recognition first
            try handler.perform([accurateRequest])
            
            guard let observations = accurateRequest.results else {
                // Fallback to fast recognition
                try handler.perform([fastRequest])
                guard let fastObservations = fastRequest.results else {
                    return "No text found in image"
                }
                
                let extractedText = fastObservations.compactMap { observation in
                    observation.topCandidates(1).first?.string
                }.joined(separator: "\n")
                
                return extractedText.isEmpty ? "No readable text found in image" : extractedText
            }
            
            // Process accurate results with confidence scoring
            var extractedText = ""
            var confidenceScores: [Float] = []
            
            for observation in observations {
                if let topCandidate = observation.topCandidates(1).first {
                    extractedText += topCandidate.string + "\n"
                    confidenceScores.append(topCandidate.confidence)
                }
            }
            
            // Calculate average confidence
            let avgConfidence = confidenceScores.reduce(0, +) / Float(confidenceScores.count)
            
            // If confidence is low, try fast recognition as well and combine results
            if avgConfidence < 0.7 {
                try handler.perform([fastRequest])
                if let fastObservations = fastRequest.results {
                    let fastText = fastObservations.compactMap { observation in
                        observation.topCandidates(1).first?.string
                    }.joined(separator: "\n")
                    
                    // Combine results if fast recognition found different text
                    if !fastText.isEmpty && fastText != extractedText {
                        extractedText = "\(extractedText)\n--- Additional text ---\n\(fastText)"
                    }
                }
            }
            
            return extractedText.isEmpty ? "No readable text found in image" : extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
            
        } catch {
            return "Error performing OCR: \(error.localizedDescription)"
        }
    }
    
    func deleteFile(at url: URL) {
        try? Foundation.FileManager.default.removeItem(at: url)
    }
}

// MARK: - Text Cleaning and Enhancement Utility
class TextCleaner: ObservableObject {
    static let shared = TextCleaner()
    
    private init() {}
    
    func cleanText(_ text: String) -> String {
        var cleanedText = text
        
        // Step 1: Basic cleaning
        cleanedText = basicCleaning(cleanedText)
        
        // Step 2: OCR-specific noise removal
        cleanedText = removeOCRNoise(cleanedText)
        
        // Step 3: Natural Language Processing enhancement
        cleanedText = enhanceWithNLP(cleanedText)
        
        // Step 4: Post-processing cleanup (fix any over-corrections)
        cleanedText = fixOverCorrections(cleanedText)
        
        // Step 5: Formatting and structure improvement
        cleanedText = improveFormatting(cleanedText)
        
        return cleanedText
    }
    
    private func basicCleaning(_ text: String) -> String {
        var cleaned = text
        
        // Remove excessive whitespace
        cleaned = cleaned.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        
        // Remove excessive newlines
        cleaned = cleaned.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        
        // Remove leading/trailing whitespace
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Fix common OCR character substitutions (more conservative approach)
        let ocrCorrections = [
            "\\|": "l", // Pipe to lowercase l
            "\\[\\]": "o", // Brackets to lowercase o
            "\\(\\)": "o", // Parentheses to lowercase o
        ]
        
        for (pattern, correct) in ocrCorrections {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: correct, options: .regularExpression)
        }
        
        // More conservative number-to-letter corrections (only in specific contexts)
        // Only replace when it's clearly a single character that should be a letter
        let conservativeCorrections = [
            "\\b0\\b": "O", // Zero to O only when it's a standalone word
            "\\b5\\b": "S", // Five to S only when it's a standalone word
            "\\b8\\b": "B", // Eight to B only when it's a standalone word
        ]
        
        for (pattern, correct) in conservativeCorrections {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: correct, options: .regularExpression)
        }
        
        return cleaned
    }
    
    private func removeOCRNoise(_ text: String) -> String {
        var cleaned = text
        
        // Remove common OCR artifacts
        let noisePatterns = [
            "\\[.*?\\]", // Remove text in brackets (often OCR artifacts)
            "\\(.*?\\)", // Remove text in parentheses (often OCR artifacts)
            "\\*+", // Remove asterisks
            "#+", // Remove hash symbols
            "~+", // Remove tildes
            "=+", // Remove equals signs
            "-{3,}", // Remove long dashes
            "_{3,}", // Remove long underscores
            "\\|+", // Remove pipes
            "\\+{2,}", // Remove multiple plus signs
        ]
        
        for pattern in noisePatterns {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        
        // Remove single character lines (often OCR noise)
        let lines = cleaned.components(separatedBy: .newlines)
        cleaned = lines.filter { $0.count > 1 }.joined(separator: "\n")
        
        // Remove lines with only special characters
        let filteredLines = cleaned.components(separatedBy: .newlines)
        cleaned = filteredLines.filter { line in
            let hasAlphanumeric = line.rangeOfCharacter(from: CharacterSet.alphanumerics) != nil
            return hasAlphanumeric || line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.joined(separator: "\n")
        
        return cleaned
    }
    
    private func enhanceWithNLP(_ text: String) -> String {
        var enhanced = text
        
        // Use Natural Language framework for text analysis
        let tagger = NLTagger(tagSchemes: [.tokenType, .lexicalClass, .nameType])
        tagger.string = enhanced
        
        // Fix common word boundary issues
        enhanced = fixWordBoundaries(enhanced, tagger: tagger)
        
        // Improve sentence structure
        enhanced = improveSentenceStructure(enhanced, tagger: tagger)
        
        // Fix common OCR word errors
        enhanced = fixCommonOCRErrors(enhanced)
        
        return enhanced
    }
    
    private func fixWordBoundaries(_ text: String, tagger: NLTagger) -> String {
        var fixed = text
        
        // Fix common word boundary issues from OCR
        let boundaryFixes = [
            "([a-z])([A-Z])": "$1 $2", // Add space between camelCase
            "([a-zA-Z])([0-9])": "$1 $2", // Add space between letters and numbers
            "([0-9])([a-zA-Z])": "$1 $2", // Add space between numbers and letters
            "([a-zA-Z])([.,!?;:])": "$1$2", // Remove space before punctuation
            "([.,!?;:])([a-zA-Z])": "$1 $2", // Add space after punctuation
        ]
        
        for (pattern, replacement) in boundaryFixes {
            fixed = fixed.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        
        return fixed
    }
    
    private func improveSentenceStructure(_ text: String, tagger: NLTagger) -> String {
        var improved = text
        
        // Split into sentences and clean each one
        let sentences = improved.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        var cleanedSentences: [String] = []
        
        for sentence in sentences {
            let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && trimmed.count > 2 {
                cleanedSentences.append(trimmed)
            }
        }
        
        // Rejoin sentences with proper punctuation
        improved = cleanedSentences.joined(separator: ". ")
        if !improved.isEmpty && !improved.hasSuffix(".") && !improved.hasSuffix("!") && !improved.hasSuffix("?") {
            improved += "."
        }
        
        return improved
    }
    
    private func fixCommonOCRErrors(_ text: String) -> String {
        var fixed = text
        
        // More conservative OCR character substitutions (only when clearly wrong)
        let commonErrors = [
            "rn": "m", // rn often misread as m (but be careful with "learn", "turn", etc.)
            "vv": "w", // vv often misread as w
            "nn": "m", // nn often misread as m (but be careful with "announce", "connect", etc.)
        ]
        
        // Only apply these corrections in specific contexts to avoid over-correction
        for (wrong, correct) in commonErrors {
            // Use word boundaries to avoid changing legitimate words
            let pattern = "\\b\(wrong)\\b"
            fixed = fixed.replacingOccurrences(of: pattern, with: correct, options: .regularExpression)
        }
        
        return fixed
    }
    
    private func fixOverCorrections(_ text: String) -> String {
        var fixed = text
        
        // Fix common over-corrections that create nonsensical text
        let overCorrections = [
            // Fix "ol" that should be "o1" or other number combinations
            "ol": "o1", // Common OCR error where "1" was replaced with "l"
            "al": "a1", // Similar issue
            "el": "e1", // Similar issue
            "il": "i1", // Similar issue
            "ul": "u1", // Similar issue
        ]
        
        // Only apply these fixes in specific contexts where they make sense
        for (wrong, correct) in overCorrections {
            // Look for patterns where a letter followed by 'l' should be a number
            let pattern = "([a-zA-Z])l(\\s|$|[^a-zA-Z])"
            fixed = fixed.replacingOccurrences(of: pattern, with: "$1\(correct.last!)$2", options: .regularExpression)
        }
        
        // Fix other common over-corrections
        let otherFixes = [
            "lol": "101", // "lol" might be "101" in some contexts
            "lal": "1a1", // Similar pattern
            "lel": "1e1", // Similar pattern
        ]
        
        for (wrong, correct) in otherFixes {
            // Only replace if it's clearly a number pattern
            let pattern = "\\b\(wrong)\\b"
            fixed = fixed.replacingOccurrences(of: pattern, with: correct, options: .regularExpression)
        }
        
        return fixed
    }
    
    private func improveFormatting(_ text: String) -> String {
        var formatted = text
        
        // Ensure proper paragraph breaks
        formatted = formatted.replacingOccurrences(of: "\n\n+", with: "\n\n", options: .regularExpression)
        
        // Fix capitalization at sentence beginnings
        formatted = fixCapitalization(formatted)
        
        // Remove excessive punctuation
        formatted = formatted.replacingOccurrences(of: "([.!?]){2,}", with: "$1", options: .regularExpression)
        
        // Ensure proper spacing around punctuation
        formatted = formatted.replacingOccurrences(of: "([.!?,:;])([a-zA-Z])", with: "$1 $2", options: .regularExpression)
        
        return formatted
    }
    
    private func fixCapitalization(_ text: String) -> String {
        var fixed = text
        
        // Split into sentences
        let sentences = fixed.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        var capitalizedSentences: [String] = []
        
        for sentence in sentences {
            let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let capitalized = String(trimmed.prefix(1).uppercased()) + String(trimmed.dropFirst())
                capitalizedSentences.append(capitalized)
            }
        }
        
        return capitalizedSentences.joined(separator: ". ")
    }
    
    // Advanced text quality assessment
    func assessTextQuality(_ text: String) -> (score: Double, issues: [String]) {
        var score = 100.0
        var issues: [String] = []
        
        // Check for excessive special characters
        let specialCharCount = text.components(separatedBy: CharacterSet.alphanumerics.inverted).joined().count
        let specialCharRatio = Double(specialCharCount) / Double(text.count)
        
        if specialCharRatio > 0.3 {
            score -= 20
            issues.append("High ratio of special characters")
        }
        
        // Check for repeated characters (OCR artifacts)
        let repeatedPattern = "(.)\\1{2,}"
        let repeatedMatches = text.range(of: repeatedPattern, options: .regularExpression)
        if repeatedMatches != nil {
            score -= 15
            issues.append("Repeated character patterns detected")
        }
        
        // Check for word length distribution
        let words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        let avgWordLength = words.reduce(0) { $0 + $1.count } / max(words.count, 1)
        
        if avgWordLength > 15 {
            score -= 10
            issues.append("Unusually long average word length")
        }
        
        // Check for sentence structure
        let sentences = text.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        let avgSentenceLength = sentences.reduce(0) { $0 + $1.count } / max(sentences.count, 1)
        
        if avgSentenceLength > 200 {
            score -= 10
            issues.append("Very long sentences detected")
        }
        
        return (max(0, score), issues)
    }
}

struct MessageItem: Identifiable {
    let id = UUID()
    let text: String
}

// MARK: - Highlight and Note Data Models
struct TextHighlight: Identifiable, Codable {
    var id = UUID()
    let text: String
    let range: NSRange
    let color: HighlightColor
    let documentName: String
    let dateCreated: Date
    var note: String?
    
    init(text: String, range: NSRange, color: HighlightColor, documentName: String, note: String? = nil) {
        self.text = text
        self.range = range
        self.color = color
        self.documentName = documentName
        self.dateCreated = Date()
        self.note = note
    }
}

enum HighlightColor: String, CaseIterable, Codable {
    case yellow = "yellow"
    case green = "green"
    case blue = "blue"
    case pink = "pink"
    case orange = "orange"
    case purple = "purple"
    
    var color: Color {
        switch self {
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .pink: return .pink
        case .orange: return .orange
        case .purple: return .purple
        }
    }
    
    var systemColor: UIColor {
        switch self {
        case .yellow: return .systemYellow
        case .green: return .systemGreen
        case .blue: return .systemBlue
        case .pink: return .systemPink
        case .orange: return .systemOrange
        case .purple: return .systemPurple
        }
    }
}

// MARK: - Highlight Manager
class HighlightManager: ObservableObject {
    static let shared = HighlightManager()
    @Published var highlights: [TextHighlight] = []
    
    private let userDefaults = UserDefaults.standard
    private let highlightsKey = "SavedHighlights"
    
    private init() {
        loadHighlights()
    }
    
    func addHighlight(_ highlight: TextHighlight) {
        highlights.append(highlight)
        saveHighlights()
    }
    
    func updateHighlightNote(_ highlightId: UUID, note: String?) {
        if let index = highlights.firstIndex(where: { $0.id == highlightId }) {
            highlights[index].note = note
            saveHighlights()
        }
    }
    
    func removeHighlight(_ highlightId: UUID) {
        highlights.removeAll { $0.id == highlightId }
        saveHighlights()
    }
    
    func getHighlights(for documentName: String) -> [TextHighlight] {
        return highlights.filter { $0.documentName == documentName }
    }
    
    private func saveHighlights() {
        if let encoded = try? JSONEncoder().encode(highlights) {
            userDefaults.set(encoded, forKey: highlightsKey)
        }
    }
    
    private func loadHighlights() {
        if let data = userDefaults.data(forKey: highlightsKey),
           let decoded = try? JSONDecoder().decode([TextHighlight].self, from: data) {
            highlights = decoded
        }
    }
}

// MARK: - Toast Notification
struct ToastNotification: View {
    let message: String
    let isSuccess: Bool
    @Binding var isShowing: Bool
    
    var body: some View {
        VStack {
            Spacer()
            
            HStack {
                Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(isSuccess ? .green : .red)
                    .font(.title2)
                
                Text(message)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isShowing = false
                }
            }
        }
    }
}

// MARK: - Highlightable Text View
struct HighlightableTextView: View {
    let text: String
    let documentName: String
    @StateObject private var highlightManager = HighlightManager.shared
    @State private var selectedText = ""
    @State private var selectedRange: NSRange?
    @State private var showingHighlightMenu = false
    @State private var showingNoteEditor = false
    @State private var noteText = ""
    @State private var selectedHighlight: TextHighlight?
    @State private var isTextSelected = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Main text view with highlighting
            SelectableTextView(
                text: text,
                documentName: documentName,
                selectedText: $selectedText,
                selectedRange: $selectedRange,
                showingHighlightMenu: $showingHighlightMenu
            )
            .frame(minHeight: 200)
            
            // Highlight menu
            if showingHighlightMenu {
                highlightMenuView
            }
        }
        .sheet(isPresented: $showingNoteEditor) {
            noteEditorView
        }
    }
    
    
    private var highlightMenuView: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Highlight Options")
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
                Button("Cancel") {
                    showingHighlightMenu = false
                    selectedText = ""
                    selectedRange = nil
                }
                .foregroundColor(.blue)
            }
            
            Text("\"\(selectedText)\"")
                .font(.body)
                .foregroundColor(.secondary)
                .italic()
                .lineLimit(2)
            
            // Color picker
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                ForEach(HighlightColor.allCases, id: \.self) { color in
                    Button(action: {
                        createHighlight(with: color)
                    }) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(color.color)
                            .frame(height: 40)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                            )
                    }
                }
            }
            
            // Add note button
            Button(action: {
                showingNoteEditor = true
            }) {
                HStack {
                    Image(systemName: "note.text")
                    Text("Add Note")
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
        .padding()
    }
    
    private var noteEditorView: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Add Note")
                    .font(.headline)
                
                Text("\"\(selectedText)\"")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .italic()
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(8)
                
                TextEditor(text: $noteText)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(8)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        showingNoteEditor = false
                        noteText = ""
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        createHighlightWithNote()
                    }
                    .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    
    private func createHighlight(with color: HighlightColor) {
        guard let range = selectedRange else { return }
        
        let highlight = TextHighlight(
            text: selectedText,
            range: range,
            color: color,
            documentName: documentName
        )
        
        highlightManager.addHighlight(highlight)
        showingHighlightMenu = false
        selectedText = ""
        selectedRange = nil
    }
    
    private func createHighlightWithNote() {
        guard let range = selectedRange else { return }
        
        let highlight = TextHighlight(
            text: selectedText,
            range: range,
            color: .yellow, // Default color for notes
            documentName: documentName,
            note: noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        
        highlightManager.addHighlight(highlight)
        showingNoteEditor = false
        showingHighlightMenu = false
        noteText = ""
        selectedText = ""
        selectedRange = nil
    }
}

// MARK: - Selectable Text View
struct SelectableTextView: UIViewRepresentable {
    let text: String
    let documentName: String
    @Binding var selectedText: String
    @Binding var selectedRange: NSRange?
    @Binding var showingHighlightMenu: Bool
    @StateObject private var highlightManager = HighlightManager.shared
    
    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.backgroundColor = UIColor.clear
        textView.font = UIFont.systemFont(ofSize: 16)
        textView.textContainerInset = UIEdgeInsets.zero
        textView.textContainer.lineFragmentPadding = 0
        
        // Set attributed text with highlights
        textView.attributedText = attributedText
        
        // Add long press gesture
        let longPressGesture = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        textView.addGestureRecognizer(longPressGesture)
        
        return textView
    }
    
    func updateUIView(_ uiView: UITextView, context: Context) {
        uiView.attributedText = attributedText
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    private var attributedText: NSAttributedString {
        let attributedString = NSMutableAttributedString(string: text)
        let range = NSRange(location: 0, length: text.count)
        
        // Set default attributes
        attributedString.addAttribute(.font, value: UIFont.systemFont(ofSize: 16), range: range)
        attributedString.addAttribute(.foregroundColor, value: UIColor.label, range: range)
        
        // Apply highlights
        for highlight in highlightManager.getHighlights(for: documentName) {
            if highlight.range.location + highlight.range.length <= text.count {
                attributedString.addAttribute(.backgroundColor, value: highlight.color.systemColor, range: highlight.range)
            }
        }
        
        return attributedString
    }
    
    class Coordinator: NSObject {
        let parent: SelectableTextView
        
        init(_ parent: SelectableTextView) {
            self.parent = parent
        }
        
        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard let textView = gesture.view as? UITextView else { return }
            
            if gesture.state == .began {
                let location = gesture.location(in: textView)
                if let textPosition = textView.closestPosition(to: location),
                   let textRange = textView.tokenizer.rangeEnclosingPosition(textPosition, with: .word, inDirection: .storage(.forward)) {
                    
                    let selectedText = textView.text(in: textRange) ?? ""
                    
                    // Convert UITextRange to NSRange
                    let startOffset = textView.offset(from: textView.beginningOfDocument, to: textRange.start)
                    let endOffset = textView.offset(from: textView.beginningOfDocument, to: textRange.end)
                    let selectedRange = NSRange(location: startOffset, length: endOffset - startOffset)
                    
                    DispatchQueue.main.async {
                        self.parent.selectedText = selectedText
                        self.parent.selectedRange = selectedRange
                        self.parent.showingHighlightMenu = true
                    }
                }
            }
        }
    }
}

// MARK: - Highlights and Notes View
struct HighlightsAndNotesView: View {
    let documentName: String
    @StateObject private var highlightManager = HighlightManager.shared
    @State private var showingNoteEditor = false
    @State private var selectedHighlight: TextHighlight?
    @State private var noteText = ""
    
    var body: some View {
        NavigationView {
            List {
                ForEach(highlightManager.getHighlights(for: documentName)) { highlight in
                    HighlightRowView(highlight: highlight) { action in
                        handleHighlightAction(action, for: highlight)
                    }
                }
                .onDelete(perform: deleteHighlights)
            }
            .navigationTitle("Highlights & Notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
            }
        }
        .sheet(isPresented: $showingNoteEditor) {
            noteEditorView
        }
    }
    
    private func handleHighlightAction(_ action: HighlightAction, for highlight: TextHighlight) {
        switch action {
        case .editNote:
            selectedHighlight = highlight
            noteText = highlight.note ?? ""
            showingNoteEditor = true
        case .delete:
            highlightManager.removeHighlight(highlight.id)
        }
    }
    
    private func deleteHighlights(offsets: IndexSet) {
        let highlights = highlightManager.getHighlights(for: documentName)
        for index in offsets {
            highlightManager.removeHighlight(highlights[index].id)
        }
    }
    
    private var noteEditorView: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Edit Note")
                    .font(.headline)
                
                Text("\"\(selectedHighlight?.text ?? "")\"")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .italic()
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(8)
                
                TextEditor(text: $noteText)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(8)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        showingNoteEditor = false
                        noteText = ""
                        selectedHighlight = nil
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        if let highlight = selectedHighlight {
                            highlightManager.updateHighlightNote(highlight.id, note: noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : noteText)
                        }
                        showingNoteEditor = false
                        noteText = ""
                        selectedHighlight = nil
                    }
                }
            }
        }
    }
}

enum HighlightAction {
    case editNote
    case delete
}

struct HighlightRowView: View {
    let highlight: TextHighlight
    let onAction: (HighlightAction) -> Void
    @State private var showingActions = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Color indicator
                RoundedRectangle(cornerRadius: 4)
                    .fill(highlight.color.color)
                    .frame(width: 20, height: 20)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(highlight.text)
                        .font(.body)
                        .foregroundColor(.primary)
                        .lineLimit(3)
                    
                    if let note = highlight.note, !note.isEmpty {
                        Text(note)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .italic()
                            .padding(.top, 4)
                    }
                    
                    Text(highlight.dateCreated.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    showingActions.toggle()
                }) {
                    Image(systemName: "ellipsis")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button(action: {
                onAction(.editNote)
            }) {
                Label("Edit Note", systemImage: "note.text")
            }
            
            Button(action: {
                onAction(.delete)
            }) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Shared Document Manager
class DocumentManager: ObservableObject {
    @Published var documents: [DocumentItem] = [
        DocumentItem(name: "Document 1.pdf", fileType: "PDF", content: "Sample content for Document 1"),
        DocumentItem(name: "Research Paper.docx", fileType: "DOCX", content: "Sample content for Research Paper"),
        DocumentItem(name: "Meeting Notes.txt", fileType: "TXT", content: "Sample content for Meeting Notes")
    ]
    
    private let fileManager = DocumentFileManager.shared
    
    func addDocument(_ document: DocumentItem) {
        DispatchQueue.main.async {
            self.documents.insert(document, at: 0)  // Insert at beginning for newest first
            print("Added document: \(document.name) with content length: \(document.content.count)")
        }
    }
    
    func removeDocument(withName name: String) {
        DispatchQueue.main.async {
            if let document = self.documents.first(where: { $0.name == name }) {
                // Delete the local file if it exists
                if let localFilePath = document.localFilePath {
                    self.fileManager.deleteFile(at: localFilePath)
                }
                self.documents.removeAll { $0.name == name }
                print("Removed document: \(name)")
            }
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
    @State private var showToast = false
    @State private var toastMessage = ""
    @State private var isToastSuccess = true
    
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
                ScannerTabView(documentManager: documentManager, showToast: $showToast, toastMessage: $toastMessage, isToastSuccess: $isToastSuccess)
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
            
            // Toast Notification Overlay
            if showToast {
                ToastNotification(message: toastMessage, isSuccess: isToastSuccess, isShowing: $showToast)
                    .zIndex(999)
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
                    
                    // Save the image data to a temporary URL first
                    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
                    try? data.write(to: tempURL)
                    
                    // Copy to our documents directory
                    guard let localFileURL = DocumentFileManager.shared.copyFile(from: tempURL, withName: fileName) else {
                        print("Failed to copy photo: \(fileName)")
                        continue
                    }
                    
                    // Clean up temp file
                    try? FileManager.default.removeItem(at: tempURL)
                    
                    // Extract actual text content from the image using OCR
                    let content = DocumentFileManager.shared.getFileContent(from: localFileURL)
                    
                    let newDocument = DocumentItem(
                        name: fileName,
                        fileType: "Image",
                        content: content,
                        localFilePath: localFileURL,
                        source: .imported
                    )
                    documentManager.addDocument(newDocument)
                    print("Photo imported: \(fileName) with extracted content length: \(content.count)")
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
        // Start accessing security-scoped resource
        let isSecuredURL = url.startAccessingSecurityScopedResource()
        defer {
            if isSecuredURL {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        let fileName = url.lastPathComponent
        let fileExtension = url.pathExtension.uppercased()
        
        // Copy the file to our local documents directory
        guard let localFileURL = DocumentFileManager.shared.copyFile(from: url, withName: fileName) else {
            print("Failed to copy file: \(fileName)")
            return
        }
        
        // Extract content from the copied file
        let content = DocumentFileManager.shared.getFileContent(from: localFileURL)
        let fileType = fileExtension.isEmpty ? "Document" : fileExtension
        
        print("File copied and processed: \(fileName) with content length: \(content.count)")
        
        let newDocument = DocumentItem(
            name: fileName,
            fileType: fileType,
            content: content,
            url: url, // Keep original URL for reference
            localFilePath: localFileURL, // Store local copy path
            source: .imported
        )
        
        documentManager.addDocument(newDocument)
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
    @Binding var showToast: Bool
    @Binding var toastMessage: String
    @Binding var isToastSuccess: Bool
    @State private var showingPhotoPicker = false
    @State private var showingDocumentPicker = false
    @State private var showingDocumentScanner = false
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
                    
                    // Save the image data to a temporary URL first
                    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
                    try? data.write(to: tempURL)
                    
                    // Copy to our documents directory
                    guard let localFileURL = DocumentFileManager.shared.copyFile(from: tempURL, withName: fileName) else {
                        print("Failed to copy scanned photo: \(fileName)")
                        await MainActor.run {
                            toastMessage = "Failed to import photo"
                            isToastSuccess = false
                            withAnimation(.easeInOut(duration: 0.3)) {
                                showToast = true
                            }
                        }
                        continue
                    }
                    
                    // Clean up temp file
                    try? FileManager.default.removeItem(at: tempURL)
                    
                    // Extract actual text content from the image using OCR
                    let content = DocumentFileManager.shared.getFileContent(from: localFileURL)
                    
                    let scannedPhotoDocument = DocumentItem(
                        name: fileName,
                        fileType: "Image",
                        content: content,
                        localFilePath: localFileURL,
                        source: .scanned
                    )
                    await MainActor.run {
                        documentManager.addDocument(scannedPhotoDocument)
                        
                        // Show success notification
                        toastMessage = "Photo imported successfully!"
                        isToastSuccess = true
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showToast = true
                        }
                    }
                    print("Scanned photo imported: \(fileName) with extracted content length: \(content.count)")
                }
            }
            await MainActor.run {
                selectedPhotoItems = []
            }
        }
    }
    
    private func importScannedFile(_ url: URL) async {
        // Start accessing security-scoped resource
        let isSecuredURL = url.startAccessingSecurityScopedResource()
        defer {
            if isSecuredURL {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        let fileName = url.lastPathComponent
        let fileExtension = url.pathExtension.uppercased()
        
        // Copy the file to our local documents directory
        guard let localFileURL = DocumentFileManager.shared.copyFile(from: url, withName: fileName) else {
            print("Failed to copy scanned file: \(fileName)")
            await MainActor.run {
                toastMessage = "Failed to import document"
                isToastSuccess = false
                withAnimation(.easeInOut(duration: 0.3)) {
                    showToast = true
                }
            }
            return
        }
        
        // Extract content from the copied file
        let content = DocumentFileManager.shared.getFileContent(from: localFileURL)
        let fileType = fileExtension.isEmpty ? "Document" : fileExtension
        
        print("Scanned file copied and processed: \(fileName) with content length: \(content.count)")
        
        let scannedFileDocument = DocumentItem(
            name: fileName,
            fileType: fileType,
            content: content,
            url: url, // Keep original URL for reference
            localFilePath: localFileURL, // Store local copy path
            source: .scanned
        )
        
        await MainActor.run {
            documentManager.addDocument(scannedFileDocument)
            
            // Show success notification
            toastMessage = "Document scanned successfully!"
            isToastSuccess = true
            withAnimation(.easeInOut(duration: 0.3)) {
                showToast = true
            }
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
                                         .padding(.horizontal, 8)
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
                                         .padding(.horizontal, 8)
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
    @State private var showingHighlights = false
    @State private var showDocumentHeader = false // Show as overlay on tap
    @StateObject private var highlightManager = HighlightManager.shared
    
    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Document Content
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Content")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            // Highlights button
                            Button(action: {
                                showingHighlights = true
                            }) {
                                Label("Highlights", systemImage: "highlighter")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                            }
                            .buttonStyle(PlainButtonStyle())
                            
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
                            BookReaderView(content: document.content)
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
            
            // Title Card Overlay - Show on tap
            if showDocumentHeader {
                VStack {
                    VStack(alignment: .leading, spacing: 12) {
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
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
                    .padding(.horizontal, 20)
                    
                    Spacer()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.3)) {
                showDocumentHeader.toggle()
            }
        }
        .navigationTitle("Document Details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingHighlights) {
            HighlightsAndNotesView(documentName: document.name)
        }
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
        VStack(alignment: .leading, spacing: 0) {
            // Sticky note content
            VStack(alignment: .leading, spacing: 8) {
                Text(note.text)
                    .font(.system(.body, design: .default))
                    .foregroundColor(.black)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .textSelection(.enabled)
                
                Spacer()
                
                HStack {
                    Spacer()
                    Text(note.createdAt, formatter: noteTimeFormatter)
                        .font(.caption2)
                        .foregroundColor(.black.opacity(0.6))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                // Sticky note shape with shadow
                ZStack {
                    // Main note body
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.yellow)
                        .shadow(color: Color.black.opacity(0.2), radius: 3, x: 2, y: 2)
                    
                    // Folded corner effect
                    VStack {
                        HStack {
                            Spacer()
                            VStack {
                                Spacer()
                                // Folded corner triangle
                                Path { path in
                                    let cornerSize: CGFloat = 20
                                    path.move(to: CGPoint(x: cornerSize, y: 0))
                                    path.addLine(to: CGPoint(x: cornerSize, y: cornerSize))
                                    path.addLine(to: CGPoint(x: 0, y: cornerSize))
                                    path.closeSubpath()
                                }
                                .fill(Color.yellow.opacity(0.7))
                                .frame(width: 20, height: 20)
                            }
                        }
                        Spacer()
                    }
                }
            )
            .overlay(
                // Delete button in top-right corner
                VStack {
                    HStack {
                        Spacer()
                        Button(action: onDelete) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.red.opacity(0.8))
                                .font(.system(size: 16))
                                .background(Color.white)
                                .clipShape(Circle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .offset(x: 8, y: -8)
                    }
                    Spacer()
                }
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .rotationEffect(.degrees(Double.random(in: -2...2))) // Slight random rotation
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
struct BookReaderView: View {
    let content: String
    @State private var currentPage = 0
    @State private var fontSize: CGFloat = 64
    @State private var lineSpacing: CGFloat = 12
    @State private var readingTheme: ReadingTheme = .sepia
    @State private var showControls = false
    @State private var readingProgress: Double = 0.0
    
    enum ReadingTheme: String, CaseIterable {
        case sepia = "Sepia"
        case white = "White"
        case dark = "Dark"
        case green = "Green"
        
        var backgroundColor: Color {
            switch self {
            case .sepia: return Color(red: 0.98, green: 0.95, blue: 0.89)
            case .white: return Color.white
            case .dark: return Color(red: 0.1, green: 0.1, blue: 0.1)
            case .green: return Color(red: 0.9, green: 0.95, blue: 0.9)
            }
        }
        
        var textColor: Color {
            switch self {
            case .sepia: return Color(red: 0.2, green: 0.15, blue: 0.1)
            case .white: return Color.black
            case .dark: return Color(red: 0.9, green: 0.9, blue: 0.9)
            case .green: return Color(red: 0.1, green: 0.2, blue: 0.1)
            }
        }
        
        var pageColor: Color {
            switch self {
            case .sepia: return Color(red: 0.98, green: 0.95, blue: 0.89)
            case .white: return Color.white
            case .dark: return Color(red: 0.15, green: 0.15, blue: 0.15)
            case .green: return Color(red: 0.95, green: 0.98, blue: 0.95)
            }
        }
    }
    private var pages: [String] {
        let wordsPerPage = 40 // Much fewer words for very large, readable text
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
    
    private var currentReadingProgress: Double {
        guard pages.count > 0 else { return 0.0 }
        return Double(currentPage + 1) / Double(pages.count)
    }
    
    private var isLandscape: Bool {
        UIDevice.current.orientation.isLandscape
    }
    
    var body: some View {
        ZStack {
            // Background with theme
            readingTheme.backgroundColor
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Minimal Top Navigation Bar
                HStack {
                    // Back button
                    Button(action: {
                        // Handle back navigation
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    // Page indicator
                    if pages.count > 1 {
                        Text("\(currentPage + 1) of \(pages.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                    }
                    
                    Spacer()
                    
                    // Settings button
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showControls.toggle()
                        }
                    }) {
                        Image(systemName: "textformat.size")
                            .font(.title2)
                            .foregroundColor(.primary)
                    }
                }
                                         .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.systemBackground).opacity(0.95))
                .shadow(color: Color.black.opacity(0.1), radius: 1, x: 0, y: 1)
                
                // Main Content Area - Direct full screen content
                GeometryReader { geometry in
                    ZStack {
                        // Direct content display - No BookPageView wrapper
                        if isLandscape && pages.count > 1 {
                            // Two-page spread for landscape
                            HStack(spacing: 20) {
                                // Left page
                                VStack {
                                    ScrollView {
                                        Text(pages[currentPage])
                                            .font(.system(size: fontSize, weight: .regular, design: .serif))
                                            .lineSpacing(lineSpacing)
                                            .foregroundColor(readingTheme.textColor)
                                            .textSelection(.enabled)
                                            .multilineTextAlignment(.leading)
                                            .padding(.horizontal, 8)
                                            .padding(.top, 16)
                                            .padding(.bottom, 60)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(readingTheme.pageColor)
                                    .cornerRadius(12)
                                    .shadow(color: Color.black.opacity(0.1), radius: 4, x: -2, y: 2)
                                    
                                    // Page number
                                    Text("\(currentPage + 1)")
                                        .font(.system(size: 12, weight: .light, design: .serif))
                                        .foregroundColor(readingTheme.textColor.opacity(0.6))
                                        .padding(.top, 8)
                                }
                                .frame(width: (geometry.size.width - 20) / 2, height: geometry.size.height - 10)
                                
                                // Right page
                                if currentPage + 1 < pages.count {
                                    VStack {
                                        ScrollView {
                                            Text(pages[currentPage + 1])
                                                .font(.system(size: fontSize, weight: .regular, design: .serif))
                                                .lineSpacing(lineSpacing)
                                                .foregroundColor(readingTheme.textColor)
                                                .textSelection(.enabled)
                                                .multilineTextAlignment(.leading)
                                                .padding(.horizontal, 8)
                                                .padding(.top, 16)
                                                .padding(.bottom, 60)
                                        }
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(readingTheme.pageColor)
                                        .cornerRadius(12)
                                        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 2, y: 2)
                                        
                                        // Page number
                                        Text("\(currentPage + 2)")
                                            .font(.system(size: 12, weight: .light, design: .serif))
                                            .foregroundColor(readingTheme.textColor.opacity(0.6))
                                            .padding(.top, 8)
                                    }
                                    .frame(width: (geometry.size.width - 20) / 2, height: geometry.size.height - 10)
                                } else {
                                    // Empty right page
                                    VStack {
                                        Spacer()
                                        Text("End of Document")
                                            .font(.system(size: fontSize * 0.8, weight: .light, design: .serif))
                                            .foregroundColor(readingTheme.textColor.opacity(0.6))
                                            .italic()
                                        Spacer()
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(readingTheme.pageColor)
                                    .cornerRadius(12)
                                    .shadow(color: Color.black.opacity(0.1), radius: 4, x: 2, y: 2)
                                    .frame(width: (geometry.size.width - 20) / 2, height: geometry.size.height - 10)
                                }
                            }
                            .padding(.horizontal, 10)
                        } else {
                            // Single page for portrait - Direct content
                            VStack {
                                ScrollView {
                                    Text(pages.isEmpty ? "" : pages[currentPage])
                                        .font(.system(size: fontSize, weight: .regular, design: .serif))
                                        .lineSpacing(lineSpacing)
                                        .foregroundColor(readingTheme.textColor)
                                        .textSelection(.enabled)
                                        .multilineTextAlignment(.leading)
                                        .padding(.horizontal, 8)
                                        .padding(.top, 16)
                                        .padding(.bottom, 60)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(readingTheme.pageColor)
                                .cornerRadius(12)
                                .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
                                
                                // Page number
                                if !pages.isEmpty {
                                    Text("\(currentPage + 1)")
                                        .font(.system(size: 12, weight: .light, design: .serif))
                                        .foregroundColor(readingTheme.textColor.opacity(0.6))
                                        .padding(.top, 8)
                                }
                            }
                            .frame(width: geometry.size.width - 20, height: geometry.size.height - 10)
                            .padding(.horizontal, 10)
                        }
                        
                        // Settings overlay
                        if showControls {
                            VStack {
                                Spacer()
                                
                                VStack(spacing: 16) {
                                    // Theme selector
                                    HStack {
                                        Text("Theme:")
                                            .font(.caption)
                                            .foregroundColor(.primary)
                                        
                                        Picker("Theme", selection: $readingTheme) {
                                            ForEach(ReadingTheme.allCases, id: \.self) { theme in
                                                Text(theme.rawValue).tag(theme)
                                            }
                                        }
                                        .pickerStyle(SegmentedPickerStyle())
                                    }
                                    
                                    // Font size controls
                                    HStack {
                                        Button(action: {
                                            if fontSize > 20 {
                                                fontSize -= 2
                                            }
                                        }) {
                                            Image(systemName: "textformat.size.smaller")
                                                .font(.title2)
                                                .foregroundColor(.primary)
                                        }
                                        
                                        Text("\(Int(fontSize))pt")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .frame(width: 40)
                                        
                                        Button(action: {
                                            if fontSize < 80 {
                                                fontSize += 2
                                            }
                                        }) {
                                            Image(systemName: "textformat.size.larger")
                                                .font(.title2)
                                                .foregroundColor(.primary)
                                        }
                                    }
                                }
                                .padding()
                                .background(Color(.systemBackground))
                                .cornerRadius(12)
                                .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
                                .padding(.horizontal, 20)
                            }
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                }
                
                // Bottom Page Thumbnails
                if pages.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(0..<min(pages.count, 20), id: \.self) { index in
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        currentPage = index
                                    }
                                }) {
                                    Text("\(index + 1)")
                                        .font(.caption2)
                                        .foregroundColor(index == currentPage ? .white : .primary)
                                        .frame(width: 30, height: 30)
                                        .background(index == currentPage ? Color.blue : Color(.systemGray5))
                                        .cornerRadius(6)
                                }
                            }
                        }
                                         .padding(.horizontal, 8)
                    }
                    .padding(.vertical, 8)
                    .background(Color(.systemBackground).opacity(0.95))
                    .shadow(color: Color.black.opacity(0.1), radius: 1, x: 0, y: -1)
                }
            }
        }
        .gesture(
            DragGesture()
                .onEnded { value in
                    let threshold: CGFloat = 100
                    
                    if pages.count > 1 {
                        if value.translation.width > threshold {
                            // Swipe right - previous page
                            withAnimation(.easeInOut(duration: 0.3)) {
                                if isLandscape {
                                    currentPage = currentPage >= 2 ? currentPage - 2 : max(0, pages.count - 2)
                                } else {
                                    currentPage = currentPage > 0 ? currentPage - 1 : pages.count - 1
                                }
                            }
                        } else if value.translation.width < -threshold {
                            // Swipe left - next page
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
    
    // MARK: - Book Page View Component
    struct BookPageView: View {
        let content: String
        let fontSize: CGFloat
        let lineSpacing: CGFloat
        let pageNumber: Int?
        let isLeftPage: Bool
        let theme: BookReaderView.ReadingTheme
        
        var body: some View {
            GeometryReader { geometry in
                ZStack {
                    // Page background
                    RoundedRectangle(cornerRadius: 12)
                        .fill(theme.pageColor)
                        .shadow(color: Color.black.opacity(0.1), radius: 4, x: isLeftPage ? -2 : 2, y: 2)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                    
                    VStack(spacing: 0) {
                        if content.isEmpty {
                            // Empty page
                            VStack {
                                Spacer()
                                if pageNumber == nil {
                                    Text("End of Document")
                                        .font(.system(size: fontSize * 0.8, weight: .light, design: .serif))
                                        .foregroundColor(theme.textColor.opacity(0.6))
                                        .italic()
                                }
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                             // Page content
                             ScrollView {
                                 VStack(alignment: .leading, spacing: 0) {
                                     Text(content)
                                         .font(.system(size: fontSize, weight: .regular, design: .serif))
                                         .lineSpacing(lineSpacing)
                                         .foregroundColor(theme.textColor)
                                         .textSelection(.enabled)
                                         .multilineTextAlignment(.leading)
                                         .padding(.horizontal, 8)
                                         .padding(.top, 16)
                                         .padding(.bottom, 60) // Extra space for page number
                                 }
                                 .frame(maxWidth: .infinity, alignment: .leading)
                             }
                             .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        
                        // Page number at bottom
                        if let pageNumber = pageNumber {
                            HStack {
                                if isLeftPage {
                                    Text("\(pageNumber)")
                                        .font(.system(size: 12, weight: .light, design: .serif))
                                        .foregroundColor(theme.textColor.opacity(0.6))
                                    Spacer()
                                } else {
                                    Spacer()
                                    Text("\(pageNumber)")
                                        .font(.system(size: 12, weight: .light, design: .serif))
                                        .foregroundColor(theme.textColor.opacity(0.6))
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
    
    #Preview {
        ContentView()
            .preferredColorScheme(.dark)
    }
}
