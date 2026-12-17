import StoreKit
import SwiftUI

/// Three consumables. They unlock nothing, and saying so on the sheet is
/// what keeps this a thank-you rather than a paywall people resent.
///
/// These are **tips**, never "donations". Apple permits a developer tip
/// through in-app purchase (3.1.1) but bars in-app fundraising unless you
/// are a registered nonprofit (3.2.2(iv)) — so the word choice decides
/// whether the app ships. It must not appear in the product names either.
@MainActor
@Observable
final class TipJar {
    enum Availability { case loading, ready, unavailable }

    static let productIDs = [
        "com.christopherrobin.biscuittin.tip.biscuit",
        "com.christopherrobin.biscuittin.tip.packet",
        "com.christopherrobin.biscuittin.tip.tin",
    ]

    var products: [Product] = []
    var availability: Availability = .loading
    var isThanking = false
    var busyProductID: String?

    func load() async {
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            products = fetched.sorted { $0.price < $1.price }
            availability = products.isEmpty ? .unavailable : .ready
        } catch {
            // No store, no network, or the products aren't configured yet.
            // The sheet just says so rather than showing dead buttons.
            availability = .unavailable
        }
    }

    func buy(_ product: Product) async {
        busyProductID = product.id
        defer { busyProductID = nil }

        do {
            switch try await product.purchase() {
            case .success(let verification):
                // Consumables are finished straight away — there is nothing
                // to restore later, because nothing was unlocked.
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    isThanking = true
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            // Nothing useful to say, and their tin is unaffected.
        }
    }

    /// Icon per tier, by the tail of the product id, so the sheet stays
    /// right even if the names and prices are edited in App Store Connect.
    static func icon(for product: Product) -> String {
        if product.id.hasSuffix("biscuit") { return "circle.circle" }
        if product.id.hasSuffix("packet") { return "rectangle.stack" }
        return "shippingbox"
    }
}

// MARK: - Sheet

struct TipJarView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var jar = TipJar()

    var body: some View {
        ZStack {
            Tin.cream.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Tin.custard)
                    .padding(.bottom, 18)

                Text(jar.isThanking ? "Thank you, honestly" : "Nice tin")
                    .font(Tin.rounded(.title, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)
                    .padding(.bottom, 9)

                Text(jar.isThanking
                     ? "That genuinely helps. Nothing has changed in the app, because there was nothing to unlock."
                     : "Biscuit Tin is free, and it stays free — no ads, no subscription, no card limit. If it's earned a thank you, there's a tin out for tips.")
                    .font(.callout)
                    .foregroundStyle(Tin.cocoaSoft)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)

                if !jar.isThanking { tiers }

                Spacer()

                Button(jar.isThanking ? "Close" : "Maybe later") { dismiss() }
                    .font(Tin.rounded(.body, weight: .semibold))
                    .foregroundStyle(Tin.cocoaSoft)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 24)
        }
        .task { await jar.load() }
    }

    @ViewBuilder
    private var tiers: some View {
        switch jar.availability {
        case .loading:
            ProgressView().tint(Tin.jam).frame(height: 128)

        case .unavailable:
            Text("The tip jar isn't reachable right now.")
                .font(.footnote)
                .foregroundStyle(Tin.cocoaFaint)
                .frame(height: 128)

        case .ready:
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    ForEach(jar.products, id: \.id) { product in
                        Button {
                            Task { await jar.buy(product) }
                        } label: {
                            TipTier(
                                product: product,
                                isBusy: jar.busyProductID == product.id
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(jar.busyProductID != nil)
                    }
                }

                Text("A tip unlocks nothing — everything in the app is already yours. It just keeps the lights on.")
                    .font(.caption)
                    .foregroundStyle(Tin.cocoaFaint)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct TipTier: View {
    var product: Product
    var isBusy: Bool

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Image(systemName: TipJar.icon(for: product))
                    .font(.system(size: 26))
                    .foregroundStyle(Tin.custard)
                    .opacity(isBusy ? 0 : 1)
                if isBusy { ProgressView().tint(Tin.jam) }
            }
            .frame(height: 30)

            Text(product.displayName)
                .font(Tin.rounded(.subheadline, weight: .medium))
                .foregroundStyle(Tin.cocoa)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(product.displayPrice)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Tin.cocoaSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 15)
        .padding(.horizontal, 8)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .overlay(
            RoundedRectangle(cornerRadius: Tin.Radius.card)
                .strokeBorder(Tin.hairline, lineWidth: 2.5)
        )
        .tinShadow(0.6)
    }
}
