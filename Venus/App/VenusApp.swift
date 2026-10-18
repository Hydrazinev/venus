import SwiftUI

@main
struct VenusApp: App {
    init() {
        // Covers are kept on disk between launches, so remembered recommendations show with their art at once.
        URLCache.shared = URLCache(memoryCapacity: 50 * 1024 * 1024, diskCapacity: 300 * 1024 * 1024)
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}
