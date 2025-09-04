//
//  ScannerView.swift
//  Readmate2
//
//  Created by Abhiraj Vengadesh on 8/27/25.
//

import SwiftUI
import VisionKit
import Vision
import PDFKit
import UIKit
import AVFoundation

struct ScannerView: View {
    @State private var showDocumentScanner = false
    @State private var scannedText: String = ""
    @State private var scannedImages: [UIImage] = []
    @State private var isProcessing = false
    @State private var showOCRResults = false
    @State private var showSaveAlert = false
    @State private var saveAlertTitle = ""
    @State private var saveAlertMessage = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if scannedImages.isEmpty {
                    // Empty state
                    VStack(spacing: 20) {
                        Image(systemName: "doc.viewfinder")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("Document Scanner")
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        Text("Scan documents and convert them to searchable text")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding()
                } else {
                    // Show scanned images and results
                    ScrollView {
                        VStack(spacing: 20) {
                            ForEach(scannedImages, id: \.self) { image in
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 300)
                                    .cornerRadius(12)
                            }
                            
                            if !scannedText.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Extracted Text")
                                        .font(.headline)
                                    
                                    ScrollView {
                                        Text(scannedText)
                                            .font(.body)
                                            .padding()
                                            .background(Color.gray.opacity(0.1))
                                            .cornerRadius(8)
                                    }
                                    .frame(maxHeight: 200)
                                }
                                .padding()
                            }
                        }
                    }
                }
                
                if isProcessing {
                    ProgressView("Processing text...")
                        .padding()
                }
                
                Button(action: {
                    showDocumentScanner = true
                }) {
                    Text(scannedImages.isEmpty ? "Start Scanning" : "Scan Another Page")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .cornerRadius(10)
                }
                .padding(.horizontal)
                
                if !scannedImages.isEmpty {
                    Button(action: {
                        processScannedImages()
                    }) {
                        Text("Extract Text")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.green)
                            .cornerRadius(10)
                    }
                    .padding(.horizontal)
                    .disabled(isProcessing)
                    
                    Button(action: {
                        saveAsSearchablePDF()
                    }) {
                        Text("Save as PDF")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.orange)
                            .cornerRadius(10)
                    }
                    .padding(.horizontal)
                }
            }
            .padding()
            .navigationTitle("Scanner")
            .sheet(isPresented: $showDocumentScanner) {
                DocumentScannerView(scannedImages: $scannedImages)
            }
            .alert("OCR Results", isPresented: $showOCRResults) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(scannedText.isEmpty ? "No text found in the scanned document" : "Text extraction completed successfully!")
            }
            .alert(saveAlertTitle, isPresented: $showSaveAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(saveAlertMessage)
            }
        }
    }
    
    private func processScannedImages() {
        isProcessing = true
        scannedText = ""
        
        // Process each image for text recognition
        let dispatchGroup = DispatchGroup()
        var extractedTexts: [String] = []
        
        for image in scannedImages {
            dispatchGroup.enter()
            recognizeText(in: image) { text in
                if let text = text {
                    extractedTexts.append(text)
                }
                dispatchGroup.leave()
            }
        }
        
        dispatchGroup.notify(queue: .main) {
            self.scannedText = extractedTexts.joined(separator: "\n\n")
            self.isProcessing = false
            self.showOCRResults = true
        }
    }
    
    private func recognizeText(in image: UIImage, completion: @escaping (String?) -> Void) {
        guard let cgImage = image.cgImage else {
            completion(nil)
            return
        }
        
        let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let request = VNRecognizeTextRequest { request, error in
            if let error = error {
                print("Text recognition error: \(error.localizedDescription)")
                completion(nil)
                return
            }
            
            guard let observations = request.results as? [VNRecognizedTextObservation] else {
                completion(nil)
                return
            }
            
            let recognizedText = observations.compactMap { observation in
                observation.topCandidates(1).first?.string
            }.joined(separator: " ")
            
            completion(recognizedText)
        }
        
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        
        do {
            try requestHandler.perform([request])
        } catch {
            print("Failed to perform text recognition: \(error.localizedDescription)")
            completion(nil)
        }
    }
    
    private func saveAsSearchablePDF() {
        guard !scannedImages.isEmpty else {
            showSaveAlert(title: "No Images", message: "Please scan some documents first.")
            return
        }
        
        isProcessing = true
        
        do {
            // Save PDF to documents directory
            let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileName = "scanned_document_\(Date().timeIntervalSince1970).pdf"
            let fileURL = documentsDir.appendingPathComponent(fileName)
            
            // Create PDF document using UIGraphicsPDFRenderer for better control
            let pdfRenderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792), // Letter size
                                                  format: UIGraphicsPDFRendererFormat())
            
            try pdfRenderer.writePDF(to: fileURL) { context in
                for image in scannedImages {
                    // Start a new page for each image
                    context.beginPage()
                    
                    // Draw the image on the page
                    let imageRect = AVMakeRect(aspectRatio: image.size, insideRect: context.pdfContextBounds)
                    image.draw(in: imageRect)
                    
                    // Add OCR text as invisible text for searchability
                    if !scannedText.isEmpty {
                        let text = scannedText
                        let attributes: [NSAttributedString.Key: Any] = [
                            .font: UIFont.systemFont(ofSize: 1),
                            .foregroundColor: UIColor.clear
                        ]
                        
                        let attributedString = NSAttributedString(string: text, attributes: attributes)
                        attributedString.draw(at: CGPoint(x: 10, y: 10))
                    }
                }
            }
            
            // Share the PDF file
            sharePDF(fileURL: fileURL)
            
            showSaveAlert(title: "Success", message: "PDF saved successfully!")
        } catch {
            showSaveAlert(title: "Error", message: "Failed to save PDF: \(error.localizedDescription)")
        }
        
        isProcessing = false
    }
    
    private func sharePDF(fileURL: URL) {
        // Use a coordinator to handle the share sheet presentation
        let activityViewController = UIActivityViewController(
            activityItems: [fileURL],
            applicationActivities: nil
        )
        
        // Get the current window scene and root view controller
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            // Present the share sheet
            rootViewController.present(activityViewController, animated: true, completion: nil)
        }
    }
    
    private func showSaveAlert(title: String, message: String) {
        saveAlertTitle = title
        saveAlertMessage = message
        showSaveAlert = true
    }
}

struct DocumentScannerView: UIViewControllerRepresentable {
    @Binding var scannedImages: [UIImage]
    @Environment(\.dismiss) var dismiss
    
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scannerViewController = VNDocumentCameraViewController()
        scannerViewController.delegate = context.coordinator
        return scannerViewController
    }
    
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var parent: DocumentScannerView
        
        init(_ parent: DocumentScannerView) {
            self.parent = parent
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            // Process each page of the scanned document
            for pageIndex in 0..<scan.pageCount {
                let image = scan.imageOfPage(at: pageIndex)
                parent.scannedImages.append(image)
            }
            parent.dismiss()
        }
        
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            print("Document scanner failed with error: \(error.localizedDescription)")
            parent.dismiss()
        }
    }
}

#Preview {
    ScannerView()
}