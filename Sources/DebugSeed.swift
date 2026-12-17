#if DEBUG
import SwiftData
import SwiftUI

/// Sample cards for looking at the app on a simulator, where there is no
/// camera and so no way to put a real card in. Compiled out of release builds
/// entirely, and even in debug it only runs when the launch argument is passed.
///
///     xcrun simctl launch <device> com.christopherrobin.biscuittin -seedSampleCards
enum DebugSeed {
    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains("-seedSampleCards")
    }

    private static let samples: [(String, String, String, [Color])] = [
        ("Mum", "Birthday", "Happy birthday darling", [Tin.jam, Tin.custard]),
        ("Mum", "Christmas", "All our love at Christmas", [Tin.pistachio, Tin.custard]),
        ("Nana Joyce", "Birthday", "Thinking of you always", [Tin.blueberry, Tin.jam]),
        ("Nana Joyce", "Easter", "A little something", [Tin.custard, Tin.pistachio]),
        ("Uncle Ray", "Wedding", "Congratulations to you both", [Tin.apricot, Tin.jam]),
        ("Dad", "Fathers Day", "Thank you for everything", [Tin.pistachio, Tin.blueberry]),
    ]

    static func populate(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Card>())) ?? 0
        guard existing == 0 else { return }

        for (index, sample) in samples.enumerated() {
            let (sender, occasion, greeting, colours) = sample
            let card = Card()
            card.sender = sender
            card.occasion = occasion
            card.receivedDate = Calendar.current.date(
                byAdding: .month, value: -index * 5, to: .now
            )
            card.notes = index == 0 ? "Came with the blue envelope." : nil
            card.isFavourite = index == 0

            let front = Page(image: image(greeting, colours, isFront: true), order: 0, kind: .cover)
            let inside = Page(image: image(greeting, colours, isFront: false), order: 1, kind: .insideLeft)
            front.card = card
            inside.card = card
            context.insert(card)
            context.insert(front)
            context.insert(inside)
        }
        try? context.save()

        // Run the real recogniser over the drawn cards, so the search
        // highlight path is exercised rather than merely compiled.
        Task { @MainActor in
            let pages = (try? context.fetch(FetchDescriptor<Page>())) ?? []
            for page in pages {
                guard let image = page.fullImage else { continue }
                let boxes = await TextRecognition.boxes(in: image)
                guard !boxes.isEmpty else { continue }
                page.textBoxes = boxes
            }
            try? context.save()
        }
    }

    /// A drawn stand-in, not a photograph — enough to check layout, thumbnails
    /// and the fan in a group tile.
    private static func image(_ greeting: String, _ colours: [Color], isFront: Bool) -> UIImage {
        let size = isFront ? CGSize(width: 620, height: 880) : CGSize(width: 880, height: 620)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(colours[0]).withAlphaComponent(0.25).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            UIColor(colours[1]).withAlphaComponent(0.55).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(
                x: size.width * 0.18, y: size.height * 0.12,
                width: size.width * 0.64, height: size.height * 0.4
            ))

            let text = isFront ? greeting : "love from\nthe family"
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            text.draw(
                in: CGRect(
                    x: 40, y: size.height * 0.62,
                    width: size.width - 80, height: size.height * 0.3
                ),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 44, weight: .medium),
                    .foregroundColor: UIColor(Tin.cocoa),
                    .paragraphStyle: style,
                ]
            )
        }
    }
}
#endif
