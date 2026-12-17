import SwiftUI
import UIKit

enum Images {
    /// Longest edge of a stored thumbnail. Covers the library fan, the
    /// review strip and search results at 3x without being a second copy
    /// of the card.
    static let thumbnailMaxEdge: CGFloat = 320

    /// JPEG rather than PNG: these are photographs of paper, and the file
    /// is a quarter the size for no visible difference.
    static let fullQuality: CGFloat = 0.85
    static let thumbnailQuality: CGFloat = 0.7

    static func encodeFull(_ image: UIImage) -> Data? {
        image.jpegData(compressionQuality: fullQuality)
    }

    static func encodeThumbnail(_ image: UIImage) -> Data? {
        downscaled(image, maxEdge: thumbnailMaxEdge).jpegData(compressionQuality: thumbnailQuality)
    }

    static func downscaled(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxEdge, longest > 0 else { return image }

        let scale = maxEdge / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

// MARK: - Page convenience

extension Page {
    var fullImage: UIImage? { imageData.flatMap(UIImage.init(data:)) }

    /// Falls back to the full image so a page saved before thumbnails
    /// existed still draws something.
    var thumbnailImage: UIImage? {
        thumbnailData.flatMap(UIImage.init(data:)) ?? fullImage
    }

    /// Store an image and its thumbnail together, so the two can't drift.
    func setImage(_ image: UIImage) {
        imageData = Images.encodeFull(image)
        thumbnailData = Images.encodeThumbnail(image)
    }

    convenience init(image: UIImage, order: Int, kind: PageKind? = nil) {
        self.init(imageData: nil, order: order, kind: kind)
        setImage(image)
    }
}

// MARK: - Drawing

struct PageImage: View {
    var page: Page
    var useFullResolution: Bool = false

    var body: some View {
        if let image = useFullResolution ? page.fullImage : page.thumbnailImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Rectangle().fill(Tin.hairline)
        }
    }
}
