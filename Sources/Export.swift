import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// Getting cards back out. A **file**, through the ordinary share sheet —
/// not a link to anything we host. Nothing is uploaded, nothing expires,
/// and nothing stops working if the app goes away.
enum CardExport {

    static func pdfData(for cards: [Card]) -> Data {
        // Bounds here are only a default; every page sets its own below, so
        // each scan keeps its real shape instead of being letterboxed.
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))

        return renderer.pdfData { context in
            for card in cards {
                for page in card.orderedPages {
                    guard let image = page.fullImage, image.size.width > 0 else { continue }
                    let bounds = CGRect(origin: .zero, size: image.size)
                    context.beginPage(withBounds: bounds, pageInfo: [:])
                    image.draw(in: bounds)
                }
            }
        }
    }

    /// Writes the PDF somewhere the share sheet can reach it, named after
    /// the card so it doesn't land in someone's Files as "document.pdf".
    static func writePDF(for cards: [Card]) -> URL? {
        let data = pdfData(for: cards)
        guard !data.isEmpty else { return nil }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(filename(for: cards))
            .appendingPathExtension("pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func filename(for cards: [Card]) -> String {
        guard cards.count == 1, let card = cards.first else {
            return "Biscuit Tin — \(cards.count) cards"
        }
        let who = card.sender?.trimmed.nilIfEmpty ?? "Card"
        let when = card.effectiveDate.formatted(.dateTime.year().month(.abbreviated))
        return "\(who) — \(when)"
    }

    static func images(for cards: [Card]) -> [UIImage] {
        cards.flatMap { $0.orderedPages.compactMap(\.fullImage) }
    }
}

// MARK: - Sheet

struct ExportView: View {
    var cards: [Card]

    @Environment(\.dismiss) private var dismiss
    @State private var format = Format.pdf
    @State private var pdfURL: URL?

    enum Format: String, CaseIterable, Identifiable {
        case pdf, images
        var id: String { rawValue }

        var title: String { self == .pdf ? "PDF" : "Images" }
        var icon: String { self == .pdf ? "doc.richtext" : "photo.on.rectangle" }
        var tint: Color { self == .pdf ? Tin.jam : Tin.pistachioDeep }
    }

    private var pageCount: Int { cards.reduce(0) { $0 + $1.orderedPages.count } }

    var body: some View {
        NavigationStack {
            ZStack {
                Tin.cream.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    summary

                    Text("Format")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Tin.cocoaFaint)
                        .textCase(.uppercase)

                    ForEach(Format.allCases) { option in
                        Button { format = option } label: {
                            FormatRow(format: option, pageCount: pageCount, isSelected: format == option)
                        }
                        .buttonStyle(.plain)
                    }

                    shareButton
                    note
                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(Tin.cocoaSoft)
                }
            }
            .task { pdfURL = CardExport.writePDF(for: cards) }
        }
    }

    private var summary: some View {
        HStack(spacing: 13) {
            if let cover = cards.first?.cover {
                PageImage(page: cover)
                    .frame(width: 48, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(cards.count == 1 ? (cards[0].displaySender) : "\(cards.count) cards")
                    .font(Tin.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(Tin.cocoa)
                Text("\(pageCount) \(pageCount == 1 ? "page" : "pages")")
                    .font(.footnote)
                    .foregroundStyle(Tin.cocoaSoft)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .tinShadow(0.7)
    }

    @ViewBuilder
    private var shareButton: some View {
        Group {
            switch format {
            case .pdf:
                if let pdfURL {
                    ShareLink(item: pdfURL) { shareLabel }
                } else {
                    shareLabel.opacity(0.5)
                }
            case .images:
                let images = CardExport.images(for: cards).map { Image(uiImage: $0) }
                if images.isEmpty {
                    shareLabel.opacity(0.5)
                } else {
                    ShareLink(items: images) { image in
                        SharePreview("Card page", image: image)
                    } label: {
                        shareLabel
                    }
                }
            }
        }
    }

    private var shareLabel: some View {
        Label("Share…", systemImage: "square.and.arrow.up")
            .font(Tin.rounded(.body, weight: .medium))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Tin.jam, in: RoundedRectangle(cornerRadius: 23))
            .shadow(color: Tin.jam.opacity(0.4), radius: 12, y: 7)
    }

    private var note: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "info.circle")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tin.blueberryDeep)
            Text("You get a **file**, not a link — it goes out through Messages, Mail, AirDrop or Files. Nothing is uploaded, nothing expires.")
                .font(.footnote)
                .foregroundStyle(Tin.blueberryDeep)
        }
        .padding(16)
        .background(Tin.blueberry.opacity(0.12), in: RoundedRectangle(cornerRadius: Tin.Radius.control))
    }
}

private struct FormatRow: View {
    var format: ExportView.Format
    var pageCount: Int
    var isSelected: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: format.icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(format.tint)
                .frame(width: 42, height: 42)
                .background(format.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: Tin.Radius.pill))

            VStack(alignment: .leading, spacing: 1) {
                Text(format.title)
                    .font(Tin.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(Tin.cocoa)
                Text(format == .pdf
                     ? "All \(pageCount) pages in order, one file"
                     : "Original scans, full resolution")
                    .font(.footnote)
                    .foregroundStyle(Tin.cocoaSoft)
            }

            Spacer()

            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 21))
                .foregroundStyle(isSelected ? Tin.jam : Tin.hairline)
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .overlay(
            RoundedRectangle(cornerRadius: Tin.Radius.card)
                .strokeBorder(isSelected ? Tin.jam : Color.clear, lineWidth: 2.5)
        )
        .tinShadow(0.6)
    }
}
