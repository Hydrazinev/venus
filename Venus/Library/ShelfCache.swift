import Foundation

/// Remembers the last recommendations so "For you" can appear instantly while a fresh copy loads.
struct ShelfCache {
    static let key = "venus.homeShelves.v1"
    static let maxShelves = 12

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> [HomeShelf] {
        guard let data = defaults.data(forKey: Self.key),
              let shelves = try? JSONDecoder().decode([HomeShelf].self, from: data) else { return [] }
        return shelves
    }

    /// An empty list is ignored, so a failed refresh can never wipe out a good saved copy.
    func save(_ shelves: [HomeShelf]) {
        guard !shelves.isEmpty,
              let data = try? JSONEncoder().encode(Array(shelves.prefix(Self.maxShelves))) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
