import SwiftUI

// App entry point. Replace the contents of the MemoryHousesApp.swift file
// that Xcode created with this file.
@main
struct MemoryHousesApp: App {
    @State private var store = RoomStore()
    @State private var profile = Profile()

    // Day 6: add `import FirebaseCore` at the top and call FirebaseApp.configure() here.
    // init() { FirebaseApp.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(profile)
                .preferredColorScheme(.light)
                .tint(.ink)
        }
    }
}

struct RootView: View {
    @Environment(Profile.self) private var profile

    var body: some View {
        if profile.isSet {
            HomeView()
        } else {
            NameView()
        }
    }
}
