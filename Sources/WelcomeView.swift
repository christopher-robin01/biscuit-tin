import LocalAuthentication
import SwiftUI

struct WelcomeView: View {
    var onDone: () -> Void
    @State private var page = 0

    var body: some View {
        ZStack(alignment: .top) {
            Tin.cream.ignoresSafeArea()

            TabView(selection: $page) {
                groupsPage.tag(0)
                scanningPage.tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack {
                Spacer()
                Button("Skip", action: onDone)
                    .font(.subheadline)
                    .foregroundStyle(Tin.cocoaFaint)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)

            VStack {
                Spacer()
                footer.padding(.horizontal, 30).padding(.bottom, 44)
            }
        }
    }

    // MARK: - Page one

    private var groupsPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()

            VStack(spacing: 11) {
                MiniGroup(name: "Mum", count: "12", colour: Tin.jam, fan: [Tin.jam, Tin.custard, Tin.blueberry, Tin.pistachio])
                    .rotationEffect(.degrees(-2))
                MiniGroup(name: "Nana Joyce", count: "9", colour: Tin.pistachio, fan: [Tin.pistachio, Tin.jam, Tin.custard])
                    .rotationEffect(.degrees(1.4))
                MiniGroup(name: "Uncle Ray", count: "new", colour: Tin.apricot, fan: [])
                    .rotationEffect(.degrees(-1))
            }
            .padding(.bottom, 36)

            Text("Your tin sorts itself")
                .font(Tin.rounded(.largeTitle, weight: .semibold))
                .foregroundStyle(Tin.cocoa)
                .padding(.bottom, 11)

            Text("Say who a card is from and they get a shelf of their own. No folders to make, nothing to file. Flip the whole tin between people, occasions and years whenever you like.")
                .font(.callout)
                .foregroundStyle(Tin.cocoaSoft)

            Spacer()
            Spacer().frame(height: 70)
        }
        .padding(.horizontal, 30)
    }

    // MARK: - Page two

    private var scanningPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()

            Image(systemName: "doc.viewfinder")
                .font(.system(size: 92, weight: .light))
                .foregroundStyle(Tin.custard)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 30)

            Text("Lay it flat, open it out")
                .font(Tin.rounded(.largeTitle, weight: .semibold))
                .foregroundStyle(Tin.cocoa)
                .padding(.bottom, 20)

            VStack(alignment: .leading, spacing: 13) {
                ScanTip(
                    icon: "book.pages",
                    tint: Tin.pistachioDeep,
                    bold: "Open the card right out.",
                    rest: "We find the fold and split it, so you can flip through it later."
                )
                ScanTip(
                    icon: "square.split.2x1",
                    tint: Tin.blueberryDeep,
                    bold: "Any background but a matching one.",
                    rest: "A cream card on a cream table is the only hard one."
                )
                ScanTip(
                    icon: "arrow.trianglehead.clockwise",
                    tint: Tin.custardDeep,
                    bold: "Crooked is fine.",
                    rest: "Wonky angles get straightened and squared off for you."
                )
                ScanTip(
                    icon: "clock",
                    tint: Tin.jamDeep,
                    bold: "Hold still, it shoots itself.",
                    rest: "Then keep going — front, inside, back — and tap Done."
                )
            }

            Spacer()
            Spacer().frame(height: 70)
        }
        .padding(.horizontal, 30)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            HStack(spacing: 7) {
                ForEach(0..<2, id: \.self) { index in
                    Capsule()
                        .fill(page == index ? Tin.jam : Tin.hairline)
                        .frame(width: page == index ? 22 : 7, height: 7)
                }
            }
            Spacer()
            Button {
                if page == 0 {
                    withAnimation { page = 1 }
                } else {
                    onDone()
                }
            } label: {
                HStack(spacing: 9) {
                    Text(page == 0 ? "Next" : "Open my tin")
                        .font(Tin.rounded(.callout, weight: .medium))
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 26)
                .frame(height: 50)
                .background(Tin.jam, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: Tin.jam.opacity(0.42), radius: 12, y: 7)
            }
        }
    }
}

// MARK: - Bits

private struct MiniGroup: View {
    var name: String
    var count: String
    var colour: Color
    var fan: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: fan.isEmpty ? 0 : 9) {
            HStack {
                Text(name)
                    .font(Tin.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)
                Spacer()
                Text(count)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(colour)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .background(colour.opacity(0.16), in: Capsule())
            }
            if !fan.isEmpty {
                HStack(spacing: -11) {
                    ForEach(Array(fan.enumerated()), id: \.offset) { _, swatch in
                        RoundedRectangle(cornerRadius: 9)
                            .fill(swatch)
                            .frame(width: 32, height: 44)
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white, lineWidth: 2))
                    }
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(colour, lineWidth: 2.5))
        .tinShadow()
    }
}

private struct ScanTip: View {
    var icon: String
    var tint: Color
    var bold: String
    var rest: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 11))

            Text("**\(bold)** \(rest)")
                .font(.subheadline)
                .foregroundStyle(Tin.cocoaSoft)
                .padding(.top, 4)
        }
    }
}

// MARK: - Locked

struct LockedView: View {
    var onUnlock: () -> Void
    @State private var failed = false

    var body: some View {
        ZStack {
            Tin.cream.ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Tin.jam)

                Text("Your tin is locked")
                    .font(Tin.rounded(.title2, weight: .semibold))
                    .foregroundStyle(Tin.cocoa)

                Button("Unlock", action: unlock)
                    .font(Tin.rounded(.body, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 30)
                    .frame(height: 50)
                    .background(Tin.jam, in: RoundedRectangle(cornerRadius: 22))

                if failed {
                    Text("Didn't work — try again.")
                        .font(.footnote)
                        .foregroundStyle(Tin.cocoaSoft)
                }
            }
        }
        .onAppear(perform: unlock)
    }

    private func unlock() {
        let context = LAContext()
        var error: NSError?

        // .deviceOwnerAuthentication, not .biometrics: it falls back to the
        // passcode. Someone with a cracked screen or a wet thumb must not be
        // locked out of their own cards.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // No passcode set at all — there is nothing to authenticate
            // against, so locking would strand them. Let them in.
            onUnlock()
            return
        }

        context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: "Unlock your tin"
        ) { success, _ in
            Task { @MainActor in
                if success { onUnlock() } else { failed = true }
            }
        }
    }
}
