//
//  ContentView.swift
//  OCR-Vision
//
//  Created by Lulwah almisfer on 08/11/2025.
//

import SwiftUI
import PDFKit
@preconcurrency import Vision

struct PDFTextExtractorView: View {
    @State private var recognizedText: String = "No text recognized yet."
    @State private var isProcessing = false

    var body: some View {
        VStack(spacing: 20) {
            Button {
                extractTextFromPDF(named: "sample")
            } label: {
                if isProcessing {
                    ProgressView()
                } else {
                    Text("Recognize Text from PDF")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isProcessing)

            ScrollView {
                Text(recognizedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .background(Color(UIColor.secondarySystemBackground))
            .cornerRadius(12)
            .padding()
        }
        .padding()
        .navigationTitle("PDF OCR with Vision")
    }

    private func extractTextFromPDF(named name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "pdf"),
              let pdfDocument = PDFDocument(url: url) else {
            recognizedText = "Failed to load PDF."
            return
        }

        isProcessing = true
        recognizedText = ""

        Task.detached {
            var allText = ""

            for pageIndex in 0..<pdfDocument.pageCount {
                guard let page = pdfDocument.page(at: pageIndex),
                      let cgImage = page.thumbnail(of: CGSize(width: 1500, height: 1500), for: .mediaBox).cgImage else {
                    continue
                }

                let text = await recognizeText(from: cgImage)
                allText += "\n--- Page \(pageIndex + 1) ---\n"
                allText += text
            }

            await MainActor.run {
                recognizedText = allText.isEmpty ? "No text detected." : allText
                isProcessing = false
            }
        }
    }

    private func recognizeText(from cgImage: CGImage) async -> String {
        await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(returning: "Error: \(error.localizedDescription)")
                    return
                }

                guard let results = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }

                let text = results.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: text)
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: "Failed: \(error.localizedDescription)")
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        PDFTextExtractorView()
    }
}
