import SwiftData
import SwiftUI

struct SearchHit: Identifiable {
    var card: Card
    var page: Page?
    var boxes: [TextBox]
    var id: UUID { card.id }
}

struct SearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Card.createdAt, order: .reverse) private var cards: [Card]
    @State private var query = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                Tin.cream.ignoresSafeArea()

                VStack(spacing: 0) {
                    field

                    if query.trimmed.count >= 2 {
                        if hits.isEmpty {
                            empty
                        } else {
                            results
                        }
                    } else {
                        hint
                        Spacer()
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(Tin.cocoaSoft)
                }
            }
        }
        .onAppear { isFocused = true }
    }

    // MARK: - Matching

    private var hits: [SearchHit] {
        let needle = query.trimmed.lowercased()
        guard needle.count >= 2 else { return [] }

        return cards.compactMap { card in
            // A page match earns a highlight, so prefer it.
            if let page = card.orderedPages.first(where: { !$0.boxes(matching: needle).isEmpty }) {
                return SearchHit(card: card, page: page, boxes: page.boxes(matching: needle))
            }
            if card.matchesDetails(needle) {
                return SearchHit(card: card, page: card.cover, boxes: [])
            }
            return nil
        }
    }

    // MARK: - Pieces

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tin.jam)
            TextField("Search cards, people, words…", text: $query)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(Color.white, in: Capsule())
        .overlay(Capsule().strokeBorder(Tin.jam, lineWidth: 2))
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Tin.cocoaSoft)
                    .padding(.horizontal, 20)

                ForEach(hits) { hit in
                    NavigationLink {
                        CardDetailView(card: hit.card, highlighting: query.trimmed)
                    } label: {
                        SearchHitRow(hit: hit, query: query.trimmed)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                }

                note.padding(.horizontal, 20).padding(.top, 6)
            }
            .padding(.bottom, 30)
        }
    }

    private var summary: String {
        let n = hits.count
        let withBoxes = hits.filter { !$0.boxes.isEmpty }.count
        let cardWord = n == 1 ? "card" : "cards"
        return withBoxes > 0
            ? "Found on \(n) \(cardWord) · tap to see it highlighted"
            : "\(n) \(cardWord)"
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Spacer()
            Text("Nothing with those words")
                .font(Tin.rounded(.headline, weight: .medium))
                .foregroundStyle(Tin.cocoa)
            Text("Handwriting is read in the background after a card is saved, so a very new card may not be searchable yet.")
                .font(.footnote)
                .foregroundStyle(Tin.cocoaSoft)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, 40)
    }

    private var hint: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Looks in names, occasions, notes, tags — and the handwriting inside your cards.")
                .font(.footnote)
                .foregroundStyle(Tin.cocoaSoft)
            note
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var note: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "sparkle.magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tin.blueberryDeep)
            Text("We never rewrite the handwriting as text — we just point at where the words are on the card, so you read it in their hand.")
                .font(.footnote)
                .foregroundStyle(Tin.blueberryDeep)
        }
        .padding(16)
        .background(Tin.blueberry.opacity(0.12), in: RoundedRectangle(cornerRadius: Tin.Radius.control))
    }
}

// MARK: - A result

struct SearchHitRow: View {
    var hit: SearchHit
    var query: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                Text(hit.card.displaySender)
                    .font(Tin.rounded(.callout, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)
                Text(hit.card.subtitleLine)
                    .font(.footnote)
                    .foregroundStyle(Tin.cocoaSoft)
                    .padding(.bottom, 11)

                if let page = hit.page, !hit.boxes.isEmpty {
                    Label(page.kind?.label ?? "Inside", systemImage: "text.alignleft")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Tin.custardDeep)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Tin.custard.opacity(0.26), in: Capsule())
                }
            }
            .padding(.top, 3)

            Spacer(minLength: 0)
        }
        .padding(13)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .tinShadow(0.7)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let page = hit.page {
            HighlightedPage(page: page, highlighting: hit.boxes.isEmpty ? nil : query)
                .frame(width: 104, height: 140)
                .background(Tin.paper)
                .clipShape(RoundedRectangle(cornerRadius: Tin.Radius.thumb))
                .overlay(
                    RoundedRectangle(cornerRadius: Tin.Radius.thumb)
                        .strokeBorder(Tin.hairline, lineWidth: 1.5)
                )
        } else {
            RoundedRectangle(cornerRadius: Tin.Radius.thumb)
                .fill(Tin.hairline)
                .frame(width: 104, height: 140)
        }
    }
}

// MARK: - Matching details

extension Card {
    func matchesDetails(_ needle: String) -> Bool {
        let haystack = [sender, occasion, notes]
            .compactMap { $0 }
            .joined(separator: " ")
            + " " + tags.joined(separator: " ")
        return haystack.lowercased().contains(needle)
    }
}
