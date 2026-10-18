import SwiftUI
import UIKit

/// Loads covers in order and keeps them in memory. A URL only counts if the server answered 200
/// with a real image: YouTube answers a missing `maxresdefault.jpg` with a tiny grey picture.
actor CoverLoader {
    static let shared = CoverLoader()
    private var cache: [URL: UIImage] = [:]

    func image(from urls: [URL]) async -> UIImage? {
        for url in CoverHostPolicy.filter(urls) {
            if let hit = cache[url] { return hit }
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: data), image.size.width >= 200 else { continue }
            cache[url] = image
            return image
        }
        return nil
    }
}

/// A square cover (center-cropped) with a music-note tile while loading or when none exists.
struct CoverImage: View {
    let item: LibraryItem
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.18)
            Image(systemName: "music.note").font(.system(size: 28)).foregroundStyle(.white.opacity(0.55))
            if let image { Image(uiImage: image).resizable().scaledToFill().transition(.opacity) }
        }
        .clipped()
        .animation(.easeIn(duration: 0.25), value: image != nil)
        .task(id: item.id) {
            image = nil
            image = await CoverLoader.shared.image(from: item.coverURLs)
        }
    }
}
