import Foundation
import SwiftData

// MARK: - Card

/// A greeting card someone was given. Pages hang off it in order.
///
/// Every property is optional or defaulted and nothing is `.unique`, because
/// CloudKit mirroring refuses both — and it refuses them at runtime, not at
/// compile time, so the rule is easy to break and expensive to discover.
@Model
final class Card {
    var id: UUID = UUID()
    var sender: String?
    var occasion: String?
    var receivedDate: Date?
    var notes: String?
    var tags: [String] = []
    var isFavourite: Bool = false
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Page.card)
    var pages: [Page]?

    init(
        sender: String? = nil,
        occasion: String? = nil,
        receivedDate: Date? = nil,
        notes: String? = nil,
        tags: [String] = [],
        isFavourite: Bool = false
    ) {
        self.id = UUID()
        self.sender = sender
        self.occasion = occasion
        self.receivedDate = receivedDate
        self.notes = notes
        self.tags = tags
        self.isFavourite = isFavourite
        self.createdAt = .now
        self.pages = []
    }

    /// Pages in reading order. The relationship is an unordered optional set
    /// as far as CloudKit is concerned, so order lives on `Page.order`.
    var orderedPages: [Page] {
        (pages ?? []).sorted { $0.order < $1.order }
    }

    var cover: Page? { orderedPages.first }

    /// The date we sort and group by: when it was received if we know,
    /// otherwise when it was scanned.
    var effectiveDate: Date { receivedDate ?? createdAt }

    var displaySender: String { sender?.trimmed.nilIfEmpty ?? "Unlabelled" }
}

// MARK: - Page

@Model
final class Page {
    var id: UUID = UUID()

    /// External storage keeps the image bytes out of the SQLite row.
    /// ponytail: fine to a few hundred cards. If libraries get big, move to
    /// file-system storage with CKAsset references and keep only paths here.
    @Attribute(.externalStorage) var imageData: Data?

    /// A small version, made once at save time.
    ///
    /// Without this the library decodes full-resolution card photographs to
    /// draw 38-point thumbnails, which janks the one screen people actually
    /// live in. Costs a few KB per page.
    @Attribute(.externalStorage) var thumbnailData: Data?

    var order: Int = 0
    var kindRaw: String?

    /// Flat concatenation of everything the recogniser read, for matching.
    /// Never shown to anyone — see `textBoxes` for why.
    var searchText: String?

    /// JSON-encoded `[TextBox]`. A blob rather than its own entity because
    /// nothing ever queries a text box on its own: we match `searchText`,
    /// then decode boxes only for the page we are about to draw.
    var textBoxData: Data?

    var card: Card?

    init(imageData: Data?, order: Int, kind: PageKind? = nil) {
        self.id = UUID()
        self.imageData = imageData
        self.order = order
        self.kindRaw = kind?.rawValue
    }

    var kind: PageKind? {
        get { kindRaw.flatMap(PageKind.init(rawValue:)) }
        set { kindRaw = newValue?.rawValue }
    }

    var textBoxes: [TextBox] {
        get {
            guard let textBoxData else { return [] }
            return (try? JSONDecoder().decode([TextBox].self, from: textBoxData)) ?? []
        }
        set {
            textBoxData = try? JSONEncoder().encode(newValue)
            searchText = newValue.map(\.text).joined(separator: " ")
        }
    }

    /// Boxes whose text contains `query`, for highlighting on the photo.
    func boxes(matching query: String) -> [TextBox] {
        let needle = query.trimmed.lowercased()
        guard !needle.isEmpty else { return [] }
        return textBoxes.filter { $0.text.lowercased().contains(needle) }
    }
}

// MARK: - Page kinds

enum PageKind: String, Codable, CaseIterable, Sendable {
    case cover
    case insideLeft
    case insideRight
    case back
    case envelope

    var label: String {
        switch self {
        case .cover: "Cover"
        case .insideLeft: "Inside left"
        case .insideRight: "Inside right"
        case .back: "Back"
        case .envelope: "Envelope"
        }
    }
}

// MARK: - Text boxes

/// A run of recognised text and where it sits on the page.
///
/// Coordinates are normalised 0–1 with the origin at the **top left**, which
/// is SwiftUI's convention, not Vision's. The flip happens once, at
/// recognition time, so nothing downstream has to remember.
struct TextBox: Codable, Hashable, Sendable {
    var text: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    /// Place this box inside a drawn image of the given size.
    func rect(in size: CGSize) -> CGRect {
        CGRect(
            x: x * size.width,
            y: y * size.height,
            width: width * size.width,
            height: height * size.height
        )
    }
}

// MARK: - Grouping

/// How the library is carved up. Groups are a query over the cards, not a
/// stored entity — which is why typing a new sender name creates a group
/// with no code behind it.
enum GroupAxis: String, CaseIterable, Identifiable, Sendable {
    case person
    case occasion
    case year

    var id: String { rawValue }

    var label: String {
        switch self {
        case .person: "Person"
        case .occasion: "Occasion"
        case .year: "Year"
        }
    }

    func key(for card: Card) -> String {
        switch self {
        case .person:
            card.sender?.trimmed.nilIfEmpty ?? "Unlabelled"
        case .occasion:
            card.occasion?.trimmed.nilIfEmpty ?? "No occasion"
        case .year:
            String(Calendar.current.component(.year, from: card.effectiveDate))
        }
    }
}

struct CardGroup: Identifiable, Sendable {
    var name: String
    var cardIDs: [UUID]
    var id: String { name }
    var count: Int { cardIDs.count }
}

enum Grouping {
    /// Buckets cards by the chosen axis, biggest first, then alphabetically
    /// so the order doesn't jitter when two groups are the same size.
    static func groups(of cards: [Card], by axis: GroupAxis) -> [CardGroup] {
        Dictionary(grouping: cards, by: { axis.key(for: $0) })
            .map { CardGroup(name: $0.key, cardIDs: $0.value.map(\.id)) }
            .sorted {
                $0.count == $1.count
                    ? $0.name.localizedStandardCompare($1.name) == .orderedAscending
                    : $0.count > $1.count
            }
    }

    /// Sender names already in use, for autocomplete — so "Mum" doesn't
    /// quietly become "mum" and split into two groups.
    static func knownSenders(in cards: [Card]) -> [String] {
        Set(cards.compactMap { $0.sender?.trimmed.nilIfEmpty })
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

// MARK: - Small helpers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
