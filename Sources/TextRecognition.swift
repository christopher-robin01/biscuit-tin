import UIKit
import Vision

/// Reads the handwriting so search can find it, and records *where* each run
/// of text sits so a result can point at it on the photograph.
///
/// We never show anyone the recognised strings. A machine's flattened
/// rendering of your grandmother's handwriting is the opposite of the point —
/// and it means accuracy only costs us a little search quality rather than
/// putting a bad transcription in front of someone.
enum TextRecognition {

    static func boxes(in image: UIImage) async -> [TextBox] {
        guard let cgImage = image.cgImage else { return [] }

        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                continuation.resume(returning: observations.compactMap(Self.box(from:)))
            }

            // .accurate over .fast: this runs once, in the background, after
            // a card is saved. Nobody is waiting on it.
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = Locale.preferredLanguages

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgOrientation)
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: [])
            }
        }
    }

    private static func box(from observation: VNRecognizedTextObservation) -> TextBox? {
        guard let candidate = observation.topCandidates(1).first else { return nil }
        let text = candidate.string.trimmed
        guard !text.isEmpty else { return nil }

        // Vision normalises with the origin at the BOTTOM left. SwiftUI puts
        // it at the top left. Flip here, once, so nothing downstream has to
        // remember which convention it is holding.
        let b = observation.boundingBox
        return TextBox(
            text: text,
            x: b.origin.x,
            y: 1 - b.origin.y - b.height,
            width: b.width,
            height: b.height
        )
    }
}

extension UIImage {
    /// Vision wants a CGImagePropertyOrientation; UIImage carries its own.
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
