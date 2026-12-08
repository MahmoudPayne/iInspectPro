import Foundation
import UIKit
import Vision

struct AboutOCRResult {
    var modelNumber: String = ""
    var serialNumber: String = ""
    var imei1: String = ""
    var imei2: String = ""
    var carrierLock: String = ""
    var rawText: String = ""
}

enum AboutOCRScanner {
    static func recognize(image: UIImage) async -> AboutOCRResult {
        guard let cgImage = image.cgImage else {
            return AboutOCRResult()
        }

        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                let result = parse(lines: lines)
                continuation.resume(returning: result)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-US", "ar-SA"]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: AboutOCRResult())
                }
            }
        }
    }

    private static func parse(lines: [String]) -> AboutOCRResult {
        var result = AboutOCRResult()
        result.rawText = lines.joined(separator: "\n")

        let fullText = result.rawText

        // 1. Model Number (e.g., MQ9T3LL/A, MLPG3CH/A, F..., N..., 3...)
        let modelPattern = #"\b[MFN3][A-Z0-9]{4,7}/[A-Z]{1,2}\b"#
        if let match = firstMatch(pattern: modelPattern, in: fullText.uppercased()) {
            result.modelNumber = match
        }

        // 2. IMEIs (15 digits, ignoring spaces)
        var foundIMEIs: [String] = []
        for line in lines {
            let digitsOnly = line.filter(\.isNumber)
            if digitsOnly.count == 15, !foundIMEIs.contains(digitsOnly) {
                foundIMEIs.append(digitsOnly)
            } else if let imeiMatch = firstMatch(pattern: #"\b\d{15}\b"#, in: line.replacingOccurrences(of: " ", with: "")) {
                if !foundIMEIs.contains(imeiMatch) {
                    foundIMEIs.append(imeiMatch)
                }
            }
        }
        if foundIMEIs.indices.contains(0) { result.imei1 = foundIMEIs[0] }
        if foundIMEIs.indices.contains(1) { result.imei2 = foundIMEIs[1] }

        // 3. Serial Number (10-12 alphanumeric uppercase, not purely digits, not model number)
        let serialPattern = #"\b(?=[A-Z0-9]{10,12}\b)(?=.*[A-Z])(?=.*\d)[A-Z0-9]{10,12}\b"#
        for line in lines {
            let upper = line.uppercased()
            if upper.contains("/") { continue }
            if let match = firstMatch(pattern: serialPattern, in: upper) {
                if match != result.modelNumber {
                    result.serialNumber = match
                    break
                }
            }
        }

        // 4. Carrier Lock
        let lowerFull = fullText.lowercased()
        if lowerFull.contains("no sim restrictions") || fullText.contains("لا توجد قيود على بطاقة") {
            result.carrierLock = "Unlocked (No SIM Restrictions)"
        } else if lowerFull.contains("sim locked") || fullText.contains("مقيد") {
            result.carrierLock = "SIM Locked"
        }

        return result
    }

    private static func firstMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let swiftRange = Range(match.range, in: text) else {
            return nil
        }
        return String(text[swiftRange])
    }
}
