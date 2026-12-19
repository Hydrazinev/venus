import SwiftUI

struct LibraryScreen: View {
    @ObservedObject var loader: LibraryLoader
    @ObservedObject var searchLoader: SearchLoader
    @ObservedObject var trackLoader: TrackListLoader
    let palette: ArtworkPalette
    let nowPlaying: NowPlaying?
    let artwork: UIImage?
    var onPick: (LibraryItem) -> Void
    var onPlayTrack: (AlbumTrack) -> Void
    var onClose: () -> Void
    var onOpenYouTube: () -> Void = {}

    enum Tab { case forYou, playlists }
    @State private var tab: Tab = .forYou
    @State private var searching = false
    @State private var detailItem: LibraryItem?
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            PosterColors.make(from: palette, allowNight: false).record.color
                .ignoresSafeArea()
            VStack(spacing: 0) {
                header
                content
                miniPlayer
            }
            .padding(.bottom, 20)
            .opacity(detailItem == nil ? 1 : 0)
            .allowsHitTesting(detailItem == nil)

            if let item = detailItem {
                TrackListScreen(item: item, loader: trackLoader,
                                onPlay: { track in onPlayTrack(track); detailItem = nil; trackLoader.close() },
                                onClose: { detailItem = nil; trackLoader.close() })
                    .transition(.opacity)
            }
        }
        .font(VenusType.text(17))
        .animation(.smooth(duration: 0.3), value: detailItem?.id)
        .onAppear { loader.refresh() }
    }

    /// Songs play right away; albums and playlists open their song list so you can choose a song.
    private func open(_ item: LibraryItem) {
        if item.kind == .song { onPick(item); return }
        detailItem = item
        trackLoader.load(item)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "record.circle").font(.system(size: 20, weight: .semibold))
                    .padding(12).background(.black.opacity(0.3), in: Circle())
            }
            if searching {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.7))
                    TextField("Search songs", text: $query)
                        .focused($searchFocused)
                        .submitLabel(.search)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onSubmit { searchLoader.search(query) }
                    if !query.isEmpty {
                        Button { query = ""; searchLoader.clear() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.6)) }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(.black.opacity(0.3), in: Capsule())
                Button("Cancel") { searching = false; query = ""; searchLoader.clear() }
            } else {
                tabButton("For you", .forYou)
                tabButton("Playlists", .playlists)
                if loader.phase == .loading && !loader.shelves.isEmpty { ProgressView().tint(.white) }   // refreshing
                Spacer()
                Button { searching = true; searchFocused = true } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .semibold))
                        .padding(12).background(.black.opacity(0.3), in: Circle())
                }
                Menu {
                    Button("Refresh library", systemImage: "arrow.clockwise") { loader.reload() }
                    Button("YouTube Music account…", systemImage: "person.crop.circle") { onOpenYouTube() }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 18, weight: .semibold))
                        .padding(12).background(.black.opacity(0.3), in: Circle())
                }
            }
        }
        .foregroundStyle(.white).padding(16)
    }

    private func tabButton(_ title: String, _ value: Tab) -> some View {
        Button { tab = value } label: {
            Text(title).font(VenusType.display(26)).opacity(tab == value ? 1 : 0.5)
                .padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }

    @ViewBuilder private var content: some View {
        if searching { searchContent } else { tabContent }
    }

    @ViewBuilder private var tabContent: some View {
        switch tab {
        case .forYou: forYou
        case .playlists: playlistsContent
        }
    }

    // MARK: Search

    @ViewBuilder private var searchContent: some View {
        switch searchLoader.phase {
        case .idle:
            Text("Type a song, artist or album and press Search.").foregroundStyle(.white.opacity(0.8)).frame(maxHeight: .infinity)
        case .loading:
            VStack(spacing: 10) { ProgressView().tint(.white); Text("Searching…").foregroundStyle(.white.opacity(0.85)) }.frame(maxHeight: .infinity)
        case .failed:
            VStack(spacing: 10) {
                Text("Couldn't read the search results.").foregroundStyle(.white.opacity(0.85))
                Button("Try again") { searchLoader.search(query) }.buttonStyle(.borderedProminent)
            }.frame(maxHeight: .infinity)
        case .loaded:
            if searchLoader.results.isEmpty {
                Text("No songs found for “\(query)”.").foregroundStyle(.white.opacity(0.85)).frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(searchLoader.results) { item in
                            Button { onPick(item) } label: { resultRow(item) }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8).frame(maxWidth: 720)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func resultRow(_ item: LibraryItem) -> some View {
        HStack(spacing: 14) {
            CoverImage(item: item)
                .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(VenusType.text(16, strong: true)).lineLimit(1)
                Text(item.subtitle).font(VenusType.text(13)).opacity(0.75).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white).padding(8).contentShape(Rectangle())
    }

    // MARK: For you (home recommendations)

    @ViewBuilder private var forYou: some View {
        if loader.shelves.isEmpty {
            emptyState(message: loader.phase == .failed ? "Couldn't read your recommendations."
                                                         : (loader.phase == .loaded ? "No recommendations found." : "Loading your recommendations…"))
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    ForEach(loader.shelves) { shelf in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(shelf.title).font(VenusType.display(22)).foregroundStyle(.white).padding(.horizontal, 24)
                            shelfRow(shelf)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func shelfRow(_ shelf: HomeShelf) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 16) {
                ForEach(shelf.items) { item in
                    Button { open(item) } label: { cover(item, size: 190, alignment: .leading) }
                        .buttonStyle(.plain)
                        .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                            view.scaleEffect(phase.isIdentity ? 1 : 0.94).opacity(phase.isIdentity ? 1 : 0.85)
                        }
                }
            }
            .padding(.horizontal, 24)
        }
    }

    // MARK: Playlists

    @ViewBuilder private var playlistsContent: some View {
        if loader.playlists.isEmpty {
            emptyState(message: loader.phase == .loading ? "Loading your library…" : "No playlists found.")
        } else {
            carousel(loader.playlists)
        }
    }

    private func emptyState(message: String) -> some View {
        VStack(spacing: 10) {
            if loader.phase == .loading { ProgressView().tint(.white) }
            Text(message).foregroundStyle(.white.opacity(0.85))
            if loader.phase == .failed { Button("Try again") { loader.reload() }.buttonStyle(.borderedProminent) }
        }
        .frame(maxHeight: .infinity)
    }

    private func carousel(_ items: [LibraryItem]) -> some View {
        GeometryReader { geo in
            let card = min(geo.size.height * 0.8, 380)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: -card * 0.35) {
                    ForEach(items) { item in
                        Button { open(item) } label: { cover(item, size: card) }
                            .buttonStyle(.plain)
                            .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                                view.rotation3DEffect(.degrees(phase.value * -55), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                                    .scaleEffect(phase.isIdentity ? 1.0 : 0.88)
                                    .opacity(phase.isIdentity ? 1 : 0.85)
                            }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, (geo.size.width - card) / 2)
            }
            .scrollTargetBehavior(.viewAligned)
            .frame(height: geo.size.height)
        }
    }

    private func cover(_ item: LibraryItem, size: CGFloat, alignment: HorizontalAlignment = .center) -> some View {
        VStack(spacing: 8) {
            CoverImage(item: item)
                .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: 3))
                .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
            VStack(alignment: alignment, spacing: 2) {
                Text(item.title).font(VenusType.text(15, strong: true)).foregroundStyle(.white).lineLimit(1)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle).font(VenusType.text(12)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                }
            }
            .frame(width: size, alignment: Alignment(horizontal: alignment, vertical: .center))
        }
        .contentShape(Rectangle())          // the whole tile is tappable, even while its cover is loading
    }

    @ViewBuilder private var miniPlayer: some View {
        if let np = nowPlaying {
            Button(action: onClose) {
                HStack(spacing: 12) {
                    Group {
                        if let artwork { Image(uiImage: artwork).resizable().scaledToFill() } else { Color.white.opacity(0.2) }
                    }
                    .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(np.title).font(VenusType.text(15, strong: true)).lineLimit(1)
                        Text(np.artist).font(VenusType.text(13)).opacity(0.8).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.white).padding(10).frame(maxWidth: 420)
                .background(.black.opacity(0.3), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
