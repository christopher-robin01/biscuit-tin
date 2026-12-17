import SwiftData
import SwiftUI

struct CardDetailView: View {
    @Bindable var card: Card

    /// Set when we arrived from a search, so the matching words can be
    /// pointed at on the photograph.
    var highlighting: String?

    @Environment(\.modelContext) private var context
    @State private var page = 0
    @State private var isEditing = false
    @State private var isExporting = false

    init(card: Card, highlighting: String? = nil) {
        self.card = card
        self.highlighting = highlighting
    }

    private var pages: [Page] { card.orderedPages }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                pager
                details
            }
        }
        .background(Tin.cream.ignoresSafeArea())
        .navigationTitle(card.displaySender)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    card.isFavourite.toggle()
                    try? context.save()
                } label: {
                    Image(systemName: card.isFavourite ? "heart.fill" : "heart")
                        .foregroundStyle(Tin.jam)
                }
                .accessibilityLabel(card.isFavourite ? "Remove from loved" : "Mark as loved")

                Button { isExporting = true } label: { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Export")

                Button("Edit") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) { CardEditView(card: card) }
        .sheet(isPresented: $isExporting) { ExportView(cards: [card]) }
        .onAppear(perform: jumpToFirstMatch)
    }

    // MARK: - Pages

    @ViewBuilder
    private var pager: some View {
        if pages.isEmpty {
            Rectangle()
                .fill(Tin.hairline)
                .frame(height: 420)
        } else {
            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, item in
                    HighlightedPage(page: item, highlighting: highlighting)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .automatic : .never))
            .frame(height: 460)
            .background(Tin.paper)
        }
    }

    /// Open on the page the search actually matched, rather than making
    /// someone swipe looking for it.
    private func jumpToFirstMatch() {
        guard let highlighting, !highlighting.trimmed.isEmpty else { return }
        if let index = pages.firstIndex(where: { !$0.boxes(matching: highlighting).isEmpty }) {
            page = index
        }
    }

    // MARK: - Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 0) {
                DetailRow(icon: "person", tint: Tin.jam, label: "From", value: card.sender)
                DetailRow(icon: "gift", tint: Tin.custard, label: "Occasion", value: card.occasion)
                DetailRow(
                    icon: "calendar",
                    tint: Tin.pistachio,
                    label: "Received",
                    value: card.receivedDate?.formatted(date: .long, time: .omitted)
                )
                DetailRow(
                    icon: "text.alignleft",
                    tint: Tin.blueberry,
                    label: "Notes",
                    value: card.notes,
                    isLast: true
                )
            }
            .padding(.horizontal, 18)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
            .tinShadow(0.7)

            if !card.tags.isEmpty {
                HStack(spacing: 8) {
                    ForEach(card.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.footnote)
                            .foregroundStyle(Tin.pistachioDeep)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Tin.pistachio.opacity(0.24), in: Capsule())
                    }
                }
            }
        }
        .padding(20)
    }
}

private struct DetailRow: View {
    var icon: String
    var tint: Color
    var label: String
    var value: String?
    var isLast = false

    var body: some View {
        if let value = value?.trimmed.nilIfEmpty {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 13) {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 19)
                    Text(label)
                        .font(.footnote)
                        .foregroundStyle(Tin.cocoaSoft)
                        .frame(width: 76, alignment: .leading)
                    Text(value)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Tin.cocoa)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 14)

                if !isLast { Divider().overlay(Tin.hairline) }
            }
        }
    }
}

// MARK: - A page, with the searched words pointed at

struct HighlightedPage: View {
    var page: Page
    var highlighting: String?

    private var boxes: [TextBox] {
        guard let highlighting else { return [] }
        return page.boxes(matching: highlighting)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                PageImage(page: page, useFullResolution: true)
                    .scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)

                // The boxes are normalised against the image, so they line up
                // only against the image's drawn frame — not the whole view.
                let frame = drawnImageFrame(in: geometry.size)
                ForEach(boxes, id: \.self) { box in
                    let rect = box.rect(in: frame.size)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Tin.custard.opacity(0.42))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Tin.custard, lineWidth: 2))
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: frame.minX + rect.minX, y: frame.minY + rect.minY)
                }
            }
        }
    }

    /// Where `scaledToFit` actually put the image inside the view.
    private func drawnImageFrame(in container: CGSize) -> CGRect {
        guard let image = page.fullImage ?? page.thumbnailImage,
              image.size.width > 0, image.size.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }

        let scale = min(container.width / image.size.width, container.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return CGRect(
            x: (container.width - size.width) / 2,
            y: (container.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
    }
}

// MARK: - Editing

struct CardEditView: View {
    @Bindable var card: Card

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var allCards: [Card]

    @State private var sender = ""
    @State private var occasion = ""
    @State private var date = Date.now
    @State private var notes = ""

    private static let occasions = [
        "Birthday", "Christmas", "Wedding", "Thank you", "New baby", "Sympathy", "Anniversary"
    ]

    private var knownSenders: [String] { Grouping.knownSenders(in: allCards) }

    /// Typing a name nobody has used creates a group, so say so.
    private var isNewPerson: Bool {
        let trimmed = sender.trimmed
        guard !trimmed.isEmpty else { return false }
        return !knownSenders.contains { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Who it's from") {
                    TextField("Mum, Nana Joyce…", text: $sender)
                        .textInputAutocapitalization(.words)

                    if isNewPerson {
                        Label {
                            Text("New person — **\(sender.trimmed)** gets their own group in your tin")
                                .font(.footnote)
                        } icon: {
                            Image(systemName: "person.badge.plus")
                        }
                        .foregroundStyle(Tin.pistachioDeep)
                    }

                    if !knownSenders.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(knownSenders.prefix(8), id: \.self) { name in
                                    Button(name) { sender = name }
                                        .font(.footnote)
                                        .buttonStyle(.bordered)
                                        .buttonBorderShape(.capsule)
                                        .tint(Tin.cocoaSoft)
                                }
                            }
                        }
                    }
                }

                Section("Occasion") {
                    TextField("Birthday, Christmas…", text: $occasion)
                        .textInputAutocapitalization(.sentences)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(Self.occasions, id: \.self) { option in
                                Button(option) { occasion = option }
                                    .font(.footnote)
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                    .tint(occasion == option ? Tin.custardDeep : Tin.cocoaSoft)
                            }
                        }
                    }
                }

                Section("Received") {
                    DatePicker("Received", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                }

                Section("Notes") {
                    TextField("Anything worth remembering", text: $notes, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            // A Form brings the system grouped grey with it, which is the one
            // surface in the app that isn't cream.
            .scrollContentBackground(.hidden)
            .background(Tin.cream)
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).font(Tin.rounded(.body, weight: .medium))
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        sender = card.sender ?? ""
        occasion = card.occasion ?? ""
        date = card.receivedDate ?? card.createdAt
        notes = card.notes ?? ""
    }

    private func save() {
        card.sender = sender.trimmed.nilIfEmpty
        card.occasion = occasion.trimmed.nilIfEmpty
        card.receivedDate = date
        card.notes = notes.trimmed.nilIfEmpty
        try? context.save()
        dismiss()
    }
}
