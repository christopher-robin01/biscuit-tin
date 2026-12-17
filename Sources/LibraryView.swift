import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Card.createdAt, order: .reverse) private var cards: [Card]

    @AppStorage("groupAxis") private var axisRaw = GroupAxis.person.rawValue
    @AppStorage("hasAskedForTip") private var hasAskedForTip = false

    @State private var isScanning = false
    @State private var isSearching = false
    @State private var isShowingSettings = false
    @State private var scanned: ScannedPages?
    @State private var isShowingTipJar = false
    @State private var noScannerHere = false

    private var axis: GroupAxis {
        get { GroupAxis(rawValue: axisRaw) ?? .person }
        nonmutating set { axisRaw = newValue.rawValue }
    }

    private var groups: [CardGroup] { Grouping.groups(of: cards, by: axis) }

    var body: some View {
        NavigationStack {
            ZStack {
                Tin.cream.ignoresSafeArea()
                Blobs.library

                if cards.isEmpty {
                    EmptyTinView(onScan: startScan)
                    settingsButton
                        .padding(.trailing, 20)
                        .padding(.top, 8)
                        .frame(
                            maxWidth: .infinity,
                            maxHeight: .infinity,
                            alignment: .topTrailing
                        )
                } else {
                    content
                }

                if !cards.isEmpty {
                    scanButton
                        .padding(.trailing, 22)
                        .padding(.bottom, 24)
                        .frame(
                            maxWidth: .infinity,
                            maxHeight: .infinity,
                            alignment: .bottomTrailing
                        )
                }
            }
            .navigationBarHidden(true)
            .alert("No camera on this device", isPresented: $noScannerHere) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Scanning needs a camera. Cards you scan on your iPhone will still turn up here.")
            }
        }
        .fullScreenCover(isPresented: $isScanning) {
            DocumentScanner(
                onFinish: { images in
                    isScanning = false
                    guard !images.isEmpty else { return }
                    scanned = ScannedPages(images: images)
                },
                onCancel: { isScanning = false }
            )
            .ignoresSafeArea()
        }
        .sheet(item: $scanned) { batch in
            ReviewView(images: batch.images) { pages in
                save(pages)
                scanned = nil
            } onCancel: {
                scanned = nil
            }
        }
        .sheet(isPresented: $isSearching) { SearchView() }
        .sheet(isPresented: $isShowingSettings) { SettingsView() }
        .sheet(isPresented: $isShowingTipJar) { TipJarView() }
    }

    // MARK: - Pieces

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                searchField
                axisPicker

                LazyVStack(spacing: 12) {
                    ForEach(groups) { group in
                        NavigationLink {
                            GroupView(name: group.name, cards: cardsIn(group))
                        } label: {
                            GroupTile(name: group.name, cards: cardsIn(group))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Biscuit Tin")
                    .font(Tin.rounded(.largeTitle, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Tin.cocoaSoft)
            }
            Spacer()
            settingsButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private var subtitle: String {
        let people = Set(cards.compactMap { $0.sender?.trimmed.nilIfEmpty }).count
        let cardWord = cards.count == 1 ? "card" : "cards"
        guard people > 0 else { return "\(cards.count) \(cardWord)" }
        return "\(cards.count) \(cardWord) · \(people) \(people == 1 ? "person" : "people")"
    }

    private var searchField: some View {
        Button { isSearching = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                Text("Search cards, people, words…")
                    .font(.subheadline)
                Spacer()
            }
            .foregroundStyle(Tin.cocoaFaint)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(Color.white, in: Capsule())
            .tinShadow(0.7)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 13)
    }

    private var axisPicker: some View {
        HStack(spacing: 8) {
            Text("Group by")
                .font(.footnote)
                .foregroundStyle(Tin.cocoaFaint)
            ForEach(GroupAxis.allCases) { option in
                Button { axis = option } label: {
                    Text(option.label)
                        .font(Tin.rounded(.subheadline, weight: axis == option ? .medium : .regular))
                        .foregroundStyle(axis == option ? .white : Tin.cocoaSoft)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            axis == option ? AnyShapeStyle(Tin.jam) : AnyShapeStyle(Color.white),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var settingsButton: some View {
        Button { isShowingSettings = true } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Tin.cocoa)
                .frame(width: 42, height: 42)
                .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.pill))
                .tinShadow(0.7)
        }
        .accessibilityLabel("Settings")
    }

    private var scanButton: some View {
        Button(action: startScan) {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .background(Tin.jam, in: RoundedRectangle(cornerRadius: 24))
                .shadow(color: Tin.jam.opacity(0.46), radius: 12, y: 8)
        }
        .accessibilityLabel("Add a card")
    }

    /// `VNDocumentCameraViewController` throws from its initialiser when the
    /// device has no document camera, so this has to be checked before the
    /// scanner is ever constructed, not inside it.
    private func startScan() {
        if ScannerAvailability.isSupported {
            isScanning = true
        } else {
            noScannerHere = true
        }
    }

    // MARK: - Saving

    private func cardsIn(_ group: CardGroup) -> [Card] {
        let wanted = Set(group.cardIDs)
        return cards.filter { wanted.contains($0.id) }
            .sorted { $0.effectiveDate > $1.effectiveDate }
    }

    private func save(_ pages: [ReviewedPage]) {
        guard !pages.isEmpty else { return }

        let card = Card(receivedDate: .now)
        context.insert(card)

        let built: [Page] = pages.enumerated().map { index, reviewed in
            let page = Page(image: reviewed.image, order: index, kind: reviewed.kind)
            page.card = card
            context.insert(page)
            return page
        }

        try? context.save()
        readHandwriting(for: built)
        considerAskingForTip()
    }

    /// Recognition happens after the card is already safely saved. Nobody
    /// waits on it, and if it never finishes the card is still a card.
    private func readHandwriting(for pages: [Page]) {
        let targets = pages.compactMap { page -> (Page, UIImage)? in
            page.fullImage.map { (page, $0) }
        }
        guard !targets.isEmpty else { return }

        Task { @MainActor in
            for (page, image) in targets {
                let boxes = await TextRecognition.boxes(in: image)
                guard !boxes.isEmpty else { continue }
                page.textBoxes = boxes
            }
            try? context.save()
        }
    }

    /// Ask once, after the app has visibly done its job — not on arrival.
    private func considerAskingForTip() {
        guard !hasAskedForTip, cards.count >= 5 else { return }
        hasAskedForTip = true
        isShowingTipJar = true
    }
}

// MARK: - A batch of fresh scans

struct ScannedPages: Identifiable {
    let id = UUID()
    let images: [UIImage]
}

// MARK: - Group tile

struct GroupTile: View {
    var name: String
    var cards: [Card]

    private var colour: Color { Tin.colour(forGroup: name) }
    private var covers: [Page] { cards.prefix(4).compactMap(\.cover) }
    private var hidden: Int { max(0, cards.count - covers.count) }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(name)
                    .font(Tin.rounded(.callout, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)
                Spacer()
                Text("\(cards.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(colour)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 3)
                    .background(colour.opacity(0.16), in: Capsule())
            }

            if !covers.isEmpty {
                CardFan(pages: covers, hidden: hidden)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.tile))
        .overlay(
            RoundedRectangle(cornerRadius: Tin.Radius.tile)
                .strokeBorder(colour, lineWidth: 2.5)
        )
        .tinShadow(0.8)
    }
}

/// The cards poking out of the group, overlapped like a hand of them.
struct CardFan: View {
    var pages: [Page]
    var hidden: Int

    var body: some View {
        HStack(spacing: -13) {
            ForEach(pages) { page in
                PageImage(page: page)
                    .frame(width: 38, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11)
                            .strokeBorder(.white, lineWidth: 2)
                    )
            }
            if hidden > 0 {
                Text("+\(hidden)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Tin.cocoaSoft)
                    .frame(width: 38, height: 52)
                    .background(Tin.hairline, in: RoundedRectangle(cornerRadius: 11))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11)
                            .strokeBorder(.white, lineWidth: 2)
                    )
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Inside a group

struct GroupView: View {
    var name: String
    var cards: [Card]

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(cards) { card in
                    NavigationLink { CardDetailView(card: card) } label: {
                        CardThumbnail(card: card)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(Tin.cream.ignoresSafeArea())
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.large)
    }
}

struct CardThumbnail: View {
    var card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let cover = card.cover {
                        PageImage(page: cover)
                    } else {
                        Tin.hairline
                    }
                }
                .aspectRatio(5.0 / 7.0, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: Tin.Radius.tile))
                .tinShadow()

                if card.isFavourite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Tin.jam)
                        .padding(6)
                        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 10))
                        .padding(10)
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(card.displaySender)
                    .font(Tin.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(Tin.cocoa)
                Text(card.subtitleLine)
                    .font(.caption)
                    .foregroundStyle(Tin.cocoaSoft)
            }
            .lineLimit(1)
        }
    }
}

extension Card {
    var subtitleLine: String {
        let month = effectiveDate.formatted(.dateTime.month(.abbreviated).year())
        guard let occasion = occasion?.trimmed.nilIfEmpty else { return month }
        return "\(occasion) · \(month)"
    }
}

// MARK: - Empty state

struct EmptyTinView: View {
    var onScan: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "shippingbox")
                .font(.system(size: 76, weight: .light))
                .foregroundStyle(Tin.custard)
                .padding(.bottom, 28)

            Text("Your tin is empty")
                .font(Tin.rounded(.title, weight: .semibold))
                .foregroundStyle(Tin.cocoa)
                .padding(.bottom, 10)

            Text("Scan a card and keep it forever. No account, no card limit, nothing to pay.")
                .font(.callout)
                .foregroundStyle(Tin.cocoaSoft)
                .multilineTextAlignment(.center)
                .padding(.bottom, 34)

            Button(action: onScan) {
                Label("Add your first card", systemImage: "camera")
                    .font(Tin.rounded(.body, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(Tin.jam, in: RoundedRectangle(cornerRadius: 24))
                    .shadow(color: Tin.jam.opacity(0.42), radius: 14, y: 8)
            }
            .padding(.bottom, 16)

            Label(
                "Cards go to your own iCloud. We have no server, so we never see them.",
                systemImage: "lock"
            )
            .font(.caption)
            .foregroundStyle(Tin.cocoaFaint)
        }
        .padding(.horizontal, 34)
    }
}

// MARK: - Background blobs

enum Blobs {
    static var library: some View {
        ZStack {
            Ellipse()
                .fill(Tin.custard.opacity(0.22))
                .frame(width: 260, height: 240)
                .offset(x: 170, y: -400)
            Ellipse()
                .fill(Tin.pistachio.opacity(0.16))
                .frame(width: 200, height: 190)
                .offset(x: -165, y: 330)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
