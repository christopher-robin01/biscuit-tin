import UIKit

/// Splits a photographed open card into its two pages.
///
/// This is the one piece VisionKit will not do for us, and the one piece
/// that can be wrong — so it never acts silently. It proposes a line, the
/// Review screen draws it, and the user can drag it or switch it off.
enum FoldSplitter {

    struct Fold {
        /// Where the fold sits, 0–1 across the width.
        var x: Double
        /// 0–1. The Review screen uses this only to decide whether to
        /// suggest splitting by default.
        var confidence: Double
    }

    /// Width we downsample to before measuring. The fold is a feature
    /// several millimetres across; megapixels add time, not accuracy.
    private static let sampleWidth = 400

    /// A spread is wider than it is tall. A card photographed closed is
    /// portrait, and has no fold to find.
    private static let minimumAspectRatio = 1.15

    static func findFold(in image: UIImage) -> Fold? {
        guard let cgImage = image.cgImage else { return nil }

        let aspect = Double(cgImage.width) / Double(max(1, cgImage.height))
        guard aspect >= minimumAspectRatio else { return nil }

        guard let columns = luminanceColumns(of: cgImage) else { return nil }
        guard let candidate = FoldMath.valley(in: columns) else { return nil }

        return Fold(
            x: Double(candidate.index) / Double(max(1, columns.count - 1)),
            confidence: candidate.confidence
        )
    }

    /// Cuts the image in two at a normalised x. Returns nil rather than a
    /// sliver if the line has been dragged to an edge.
    static func split(_ image: UIImage, atNormalisedX x: Double) -> (left: UIImage, right: UIImage)? {
        guard let cgImage = image.cgImage else { return nil }

        let width = cgImage.width
        let height = cgImage.height
        let cut = Int((Double(width) * x).rounded())

        // Both halves need to be worth keeping.
        let margin = max(8, width / 50)
        guard cut > margin, cut < width - margin else { return nil }

        guard
            let leftCG = cgImage.cropping(to: CGRect(x: 0, y: 0, width: cut, height: height)),
            let rightCG = cgImage.cropping(to: CGRect(x: cut, y: 0, width: width - cut, height: height))
        else { return nil }

        return (
            UIImage(cgImage: leftCG, scale: image.scale, orientation: image.imageOrientation),
            UIImage(cgImage: rightCG, scale: image.scale, orientation: image.imageOrientation)
        )
    }

    // MARK: - Measuring

    /// Mean brightness of each column, over the middle of the image.
    ///
    /// The top and bottom fifths are skipped: that is where the card's own
    /// edge shadow and whatever it is lying on tend to be, and both are
    /// darker than the fold we are hunting.
    private static func luminanceColumns(of cgImage: CGImage) -> [Double]? {
        let width = sampleWidth
        let height = max(1, Int(Double(cgImage.height) / Double(cgImage.width) * Double(width)))
        guard height >= 16 else { return nil }

        guard
            let space = CGColorSpace(name: CGColorSpace.linearGray),
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: space,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            )
        else { return nil }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let raw = context.data else { return nil }

        let pixels = raw.bindMemory(to: UInt8.self, capacity: width * height)
        let top = height / 5
        let bottom = height - height / 5
        guard top < bottom else { return nil }
        let rows = Double(bottom - top)

        return (0..<width).map { x in
            var total = 0.0
            for y in top..<bottom {
                total += Double(pixels[y * width + x])
            }
            return total / rows
        }
    }
}
