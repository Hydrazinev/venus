import Foundation

/// Turns rows scraped from the Library pages into `LibraryItem`s. Rows that do not look like
/// a playable item (the "New playlist" tile, empty titles, odd links) are dropped.
enum LibrarySource {
    static func parse(_ rows: [[String: Any]], kind: LibraryItem.Kind) -> [LibraryItem] {
        var seen = Set<String>()
        return rows.compactMap { row in
            guard let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let href = row["href"] as? String, let id = identifier(from: href, kind: kind),
                  seen.insert(id).inserted
            else { return nil }
            return LibraryItem(id: id, title: title,
                               subtitle: (row["subtitle"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                               artworkURL: upscaled(row["img"] as? String), kind: kind)
        }
    }

    private static func identifier(from href: String, kind: LibraryItem.Kind) -> String? {
        switch kind {
        case .song: return value(after: "watch?v=", in: href)
        case .playlist:
            guard let range = href.range(of: "list=") else { return nil }
            let id = href[range.upperBound...].prefix { $0 != "&" }
            return id.isEmpty ? nil : String(id)
        case .album:
            guard let range = href.range(of: "browse/") else { return nil }
            let id = href[range.upperBound...].prefix { $0 != "?" && $0 != "&" }
            return id.isEmpty ? nil : String(id)
        }
    }

    private static func upscaled(_ src: String?, side: Int = 512) -> URL? {
        // Lazy cards hold a 1-pixel `data:` GIF until they are scrolled into view; that is not a cover.
        guard let src, !src.isEmpty, !src.hasPrefix("data:") else { return nil }
        return URL(string: src.replacingOccurrences(of: "=w\\d+-h\\d+", with: "=w\(side)-h\(side)", options: .regularExpression))
    }

    // MARK: Home recommendations

    /// Parses shelves scraped from the home page: `[{title, rows: [{title, subtitle, href, img}]}]`.
    /// The kind of each card comes from its link (`watch?v=` song, `playlist?list=` playlist,
    /// `browse/MPREb_` album); anything else is dropped, and so are shelves left empty.
    static func parseShelves(_ raw: [[String: Any]]) -> [HomeShelf] {
        raw.compactMap { shelf in
            guard let rows = shelf["rows"] as? [[String: Any]] else { return nil }
            var seen = Set<String>()
            let items: [LibraryItem] = rows.compactMap { row in
                guard let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                      let href = row["href"] as? String, let (kind, id) = classify(href), seen.insert(id).inserted
                else { return nil }
                return LibraryItem(id: id, title: title,
                                   subtitle: collapsed(row["subtitle"] as? String),
                                   artworkURL: upscaled(row["img"] as? String), kind: kind)
            }
            guard !items.isEmpty else { return nil }
            let name = (shelf["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return HomeShelf(title: (name?.isEmpty == false ? name! : "Recommended"), items: items)
        }
    }

    /// Parses a scraped album/playlist page: `{title, cover, rows: [{index, title, subtitle, duration, href}]}`.
    /// Returns nil when there is no playable song, so callers can show an error instead of an empty list.
    static func parseDetail(_ raw: [String: Any]) -> AlbumDetail? {
        guard let rows = raw["rows"] as? [[String: Any]] else { return nil }
        var seen = Set<String>()
        let tracks: [AlbumTrack] = rows.compactMap { row in
            guard let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let href = row["href"] as? String, let id = value(after: "watch?v=", in: href), seen.insert(id).inserted
            else { return nil }
            var playPath = "watch?v=\(id)"
            if let list = value(after: "list=", in: href) { playPath += "&list=\(list)" }
            let number = (row["index"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return AlbumTrack(id: id, number: (number?.isEmpty == false) ? number : nil, title: title,
                              subtitle: collapsed(row["subtitle"] as? String),
                              duration: collapsed(row["duration"] as? String),
                              playURL: URL(string: "https://music.youtube.com/" + playPath)!)
        }
        guard !tracks.isEmpty else { return nil }
        return AlbumDetail(title: collapsed(raw["title"] as? String), coverURL: upscaled(raw["cover"] as? String, side: 600), tracks: tracks)
    }

    /// Search rows carry stray line breaks and indentation inside the text; squash them to single spaces.
    private static func collapsed(_ text: String?) -> String {
        (text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func classify(_ href: String) -> (LibraryItem.Kind, String)? {
        if let id = value(after: "watch?v=", in: href) { return (.song, id) }
        if href.contains("playlist?list="), let id = value(after: "list=", in: href) { return (.playlist, id) }
        if href.contains("browse/MPRE"), let id = value(after: "browse/", in: href) { return (.album, id) }
        return nil
    }

    private static func value(after marker: String, in href: String) -> String? {
        guard let range = href.range(of: marker) else { return nil }
        let id = href[range.upperBound...].prefix { $0 != "&" && $0 != "?" }
        return id.isEmpty ? nil : String(id)
    }
}

enum MusicURL {
    /// `https://music.youtube.com/search?q=...`, or nil for an empty query.
    static func search(_ query: String) -> URL? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return nil }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=#?")
        guard let encoded = q.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "https://music.youtube.com/search?q=\(encoded)")
    }
}
