import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var cards: [Card]

    @AppStorage("lockWithBiometrics") private var lockWithBiometrics = false
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = true

    @State private var iCloud = ICloudStatus.checking
    @State private var storeBytes: Int64?
    @State private var isExporting = false
    @State private var isShowingTipJar = false

    enum ICloudStatus {
        case checking, on, signedOut, restricted, unavailable

        var line: String {
            switch self {
            case .checking: "Checking…"
            case .on: "On — your cards reach your other devices"
            case .signedOut: "Not signed in to iCloud. Cards stay on this device"
            case .restricted: "Restricted on this device. Cards stay here"
            case .unavailable: "Unavailable. Cards stay on this device"
            }
        }

        var isHealthy: Bool { self == .on || self == .checking }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tin.cream.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        syncCard
                        actionsCard
                        whereItLivesCard
                        freeForeverCard
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $isExporting) { ExportView(cards: cards) }
            .sheet(isPresented: $isShowingTipJar) { TipJarView() }
            .task {
                await checkICloud()
                await measureStore()
            }
        }
    }

    // MARK: - Cards

    private var syncCard: some View {
        VStack(spacing: 0) {
            SettingRow(
                icon: "icloud",
                tint: iCloud.isHealthy ? Tin.pistachio : Tin.apricot,
                title: "iCloud sync",
                subtitle: iCloud.line
            )
            Divider().overlay(Tin.hairline)

            SettingRow(
                icon: "lock",
                tint: Tin.jam,
                title: "Face ID lock",
                subtitle: "Hide the tin until you look"
            ) {
                Toggle("", isOn: $lockWithBiometrics).labelsHidden().tint(Tin.jam)
            }
            Divider().overlay(Tin.hairline)

            SettingRow(
                icon: "internaldrive",
                tint: Tin.custard,
                title: "Storage",
                subtitle: storageLine,
                isLast: true
            )
        }
        .padding(.horizontal, 18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .tinShadow(0.7)
    }

    private var actionsCard: some View {
        VStack(spacing: 0) {
            Button { isExporting = true } label: {
                SettingRow(
                    icon: "square.and.arrow.up",
                    tint: Tin.blueberry,
                    title: "Export everything",
                    subtitle: nil
                ) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tin.cocoaFaint)
                }
            }
            .buttonStyle(.plain)
            .disabled(cards.isEmpty)

            Divider().overlay(Tin.hairline)

            Button { isShowingTipJar = true } label: {
                SettingRow(
                    icon: "heart",
                    tint: Tin.jam,
                    title: "Leave a tip",
                    subtitle: "Unlocks nothing. Keeps the lights on"
                ) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tin.cocoaFaint)
                }
            }
            .buttonStyle(.plain)

            Divider().overlay(Tin.hairline)

            Button { hasSeenWelcome = false; dismiss() } label: {
                SettingRow(
                    icon: "questionmark.circle",
                    tint: Tin.cocoaSoft,
                    title: "Show the welcome again",
                    subtitle: nil,
                    isLast: true
                ) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tin.cocoaFaint)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Tin.Radius.card))
        .tinShadow(0.7)
    }

    private var whereItLivesCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Where your cards live", systemImage: "iphone.and.arrow.forward")
                .font(Tin.rounded(.subheadline, weight: .medium))
                .foregroundStyle(Tin.pistachioDeep)
            Text("On this device, and in your iCloud. Open the app on an iPad or a new phone signed in to the same Apple Account and they're already there — nothing to restore, nothing to log in to.")
                .font(.footnote)
                .foregroundStyle(Tin.pistachioDeep)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .background(Tin.pistachio.opacity(0.16), in: RoundedRectangle(cornerRadius: Tin.Radius.card))
    }

    private var freeForeverCard: some View {
        VStack(spacing: 5) {
            Text("Free forever, honestly")
                .font(Tin.rounded(.subheadline, weight: .medium))
                .foregroundStyle(Tin.custardDeep)
            Text("No ads, no accounts, no card limit. Your cards sit in your own iCloud, so they cost us nothing to keep.")
                .font(.footnote)
                .foregroundStyle(Tin.custardDeep)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(17)
        .background(Tin.custard.opacity(0.2), in: RoundedRectangle(cornerRadius: Tin.Radius.card))
    }

    // MARK: - Facts

    private var storageLine: String {
        let cardWord = cards.count == 1 ? "card" : "cards"
        guard let storeBytes else { return "\(cards.count) \(cardWord)" }
        let size = ByteCountFormatter.string(fromByteCount: storeBytes, countStyle: .file)
        return "\(cards.count) \(cardWord) · \(size) of your iCloud"
    }

    /// Deliberately not CloudKit. `CKContainer` raises an Objective-C exception
    /// — uncatchable from Swift, so it takes the whole app down — when the build
    /// carries no iCloud entitlement, which is every unsigned developer build.
    /// `ubiquityIdentityToken` answers the question this row actually asks
    /// ("is this device signed in to iCloud?") and cannot throw.
    ///
    /// ponytail: loses CloudKit's finer states (restricted, temporarily
    /// unavailable). Reinstate `CKContainer.accountStatus()` here if the row
    /// ever needs to tell those apart — by then the app will be signed.
    private func checkICloud() async {
        iCloud = FileManager.default.ubiquityIdentityToken == nil ? .signedOut : .on
    }

    /// Measured by walking the store directory rather than summing
    /// `imageData.count`, which would pull every card's photographs off disk
    /// and into memory just to put a number on a settings row.
    private func measureStore() async {
        storeBytes = await Task.detached(priority: .utility) { measureApplicationSupport() }.value
    }
}

/// Synchronous on purpose. `FileManager.enumerator` hands back an `NSEnumerator`,
/// and iterating one directly inside an async closure is an error under Swift 6.
private func measureApplicationSupport() -> Int64 {
    let fm = FileManager.default
    guard let root = try? fm.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: false
    ) else { return 0 }

    guard let walker = fm.enumerator(
        at: root,
        includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey]
    ) else { return 0 }

    var total: Int64 = 0
    for case let url as URL in walker {
        let values = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey])
        guard values?.isRegularFile == true else { continue }
        total += Int64(values?.totalFileAllocatedSize ?? 0)
    }
    return total
}

// MARK: - Row

private struct SettingRow<Trailing: View>: View {
    var icon: String
    var tint: Color
    var title: String
    var subtitle: String?
    var isLast = false
    @ViewBuilder var trailing: () -> Trailing

    init(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String?,
        isLast: Bool = false,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.icon = icon
        self.tint = tint
        self.title = title
        self.subtitle = subtitle
        self.isLast = isLast
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tin.cocoa)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Tin.cocoaSoft)
                }
            }

            Spacer()
            trailing()
        }
        .padding(.vertical, 15)
    }
}
