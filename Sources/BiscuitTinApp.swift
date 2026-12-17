import SwiftData
import SwiftUI

@main
struct BiscuitTinApp: App {
    /// Cards live in the user's own iCloud private database. This one line
    /// is why the app has no backend, no accounts and no running costs.
    private let container: ModelContainer

    init() {
        let schema = Schema([Card.self, Page.self])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // A container that won't open means no cards at all, so there is
            // nothing useful to degrade to. Crash loudly in development
            // rather than ship an app that silently forgets things.
            fatalError("Could not open the tin: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .task {
                    #if DEBUG
                    if DebugSeed.isRequested {
                        DebugSeed.populate(container.mainContext)
                    }
                    #endif
                }
        }
        .modelContainer(container)
    }
}

// MARK: - Root

struct RootView: View {
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("lockWithBiometrics") private var lockWithBiometrics = false
    @State private var isUnlocked = false

    var body: some View {
        Group {
            if !hasSeenWelcome {
                WelcomeView { hasSeenWelcome = true }
            } else if lockWithBiometrics && !isUnlocked {
                LockedView { isUnlocked = true }
            } else {
                LibraryView()
            }
        }
        .tint(Tin.jam)
        .onChange(of: scenePhase) { _, phase in
            // Re-lock when the app leaves the screen, not when it comes back —
            // otherwise the tin is briefly visible in the app switcher.
            if phase != .active && lockWithBiometrics {
                isUnlocked = false
            }
        }
    }
}
