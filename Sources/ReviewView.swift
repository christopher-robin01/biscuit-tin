import SwiftUI

/// One page as it will be saved, after any splitting.
struct ReviewedPage {
    var image: UIImage
    var kind: PageKind?
}

/// One thing the camera handed us, plus what we propose doing with it.
private struct ScanItem: Identifiable {
    let id = UUID()
    var image: UIImage
    var foldX: Double?
    var shouldSplit: Bool

    init(image: UIImage) {
        self.image = image
        let fold = FoldSplitter.findFold(in: image)
        self.foldX = fold?.x
        // Only pre-tick the box when we are reasonably sure. A split nobody
        // asked for is worse than a spread they can split themselves.
        self.shouldSplit = (fold?.confidence ?? 0) >= 0.4
    }

    var canSplit: Bool { foldX != nil }
}

struct ReviewView: View {
    var images: [UIImage]
    var onSave: ([ReviewedPage]) -> Void
    var onCancel: () -> Void

    @State private var items: [ScanItem]
    @State private var selection = 0

    init(images: [UIImage], onSave: @escaping ([ReviewedPage]) -> Void, onCancel: @escaping () -> Void) {
        self.images = images
        self.onSave = onSave
        self.onCancel = onCancel
        _items = State(initialValue: images.map(ScanItem.init(image:)))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tin.cream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        preview
                        if current?.canSplit == true { splitControl }
                        pageStrip
                        if current?.canSplit == true { explainer }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back", action: onCancel).foregroundStyle(Tin.cocoaSoft)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(reviewedPages()) }
                        .font(Tin.rounded(.body, weight: .medium))
                }
            }
        }
    }

    private var current: ScanItem? {
        items.indices.contains(selection) ? items[selection] : nil
    }

    // MARK: - Preview with the fold line

    @ViewBuilder
    private var preview: some View {
        if let item = current {
            VStack(spacing: 0) {
                GeometryReader { geometry in
                    ZStack {
                        Image(uiImage: item.image)
                            .resizable()
                            .scaledToFit()

                        if item.shouldSplit, let x = item.foldX {
                            foldLine(at: x, in: geometry.size)
                        }
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                }
                .aspectRatio(item.image.size.width / max(1, item.image.size.height), contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: Tin.Radius.thumb))
                .overlay(alignment: .topLeading) {
                    if item.canSplit {
                        Text("FOLD FOUND")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Tin.pistachioDeep)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Tin.pistachio.opacity(0.92), in: RoundedRectangle(cornerRadius: 10))
                            .padding(9)
                    }
                }
            }
            .padding(14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.tile))
            .tinShadow()
        }
    }

    private func foldLine(at x: Double, in size: CGSize) -> some View {
        let position = x * size.width

        return ZStack {
            Path { path in
                path.move(to: CGPoint(x: position, y: 0))
                path.addLine(to: CGPoint(x: position, y: size.height))
            }
            .stroke(Tin.pistachio, style: StrokeStyle(lineWidth: 2.5, dash: [7, 6]))

            handle.position(x: position, y: 0)
            handle.position(x: position, y: size.height)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard size.width > 0, items.indices.contains(selection) else { return }
                    // Keep the line away from the very edges: a two-pixel
                    // "page" helps nobody.
                    items[selection].foldX = min(0.9, max(0.1, value.location.x / size.width))
                }
        )
    }

    private var handle: some View {
        Circle()
            .fill(Tin.pistachio)
            .frame(width: 16, height: 16)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
    }

    // MARK: - Split toggle

    private var splitControl: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Split into two pages")
                    .font(Tin.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(Tin.cocoa)
                Text("Drag the line if it landed wrong")
                    .font(.caption)
                    .foregroundStyle(Tin.cocoaSoft)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { current?.shouldSplit ?? false },
                set: { newValue in
                    guard items.indices.contains(selection) else { return }
                    items[selection].shouldSplit = newValue
                }
            ))
            .labelsHidden()
            .tint(Tin.pistachio)
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .tinShadow(0.7)
    }

    // MARK: - Resulting pages

    private var pageStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(reviewedPages().count) pages")
                .font(.caption.weight(.bold))
                .foregroundStyle(Tin.cocoaFaint)
                .textCase(.uppercase)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button { selection = index } label: {
                            Image(uiImage: item.image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 74, height: 98)
                                .clipShape(RoundedRectangle(cornerRadius: 15))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 15)
                                        .strokeBorder(
                                            index == selection ? Tin.jam : Tin.hairline,
                                            lineWidth: 3
                                        )
                                )
                                .overlay(alignment: .bottomTrailing) {
                                    if item.shouldSplit {
                                        Image(systemName: "book.pages")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(4)
                                            .background(Tin.pistachio, in: Circle())
                                            .padding(5)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var explainer: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "book.pages")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tin.pistachioDeep)
            Text("Splitting the fold lets you flip through the card page by page, the way you would holding it. Turn it off to keep the spread as one wide page.")
                .font(.footnote)
                .foregroundStyle(Tin.pistachioDeep)
        }
        .padding(16)
        .background(Tin.pistachio.opacity(0.16), in: RoundedRectangle(cornerRadius: Tin.Radius.control))
    }

    // MARK: - Building what gets saved

    private func reviewedPages() -> [ReviewedPage] {
        var pages: [ReviewedPage] = []

        for item in items {
            if item.shouldSplit, let x = item.foldX,
               let halves = FoldSplitter.split(item.image, atNormalisedX: x) {
                pages.append(ReviewedPage(image: halves.left, kind: .insideLeft))
                pages.append(ReviewedPage(image: halves.right, kind: .insideRight))
            } else {
                pages.append(ReviewedPage(image: item.image, kind: nil))
            }
        }

        // Whatever ends up first is the cover — it's what shows in the tin.
        if !pages.isEmpty, pages[0].kind == nil || pages[0].kind == .insideLeft {
            pages[0].kind = .cover
        }
        return pages
    }
}
