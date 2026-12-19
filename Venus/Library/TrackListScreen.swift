import SwiftUI

/// The songs on an album or playlist. Tapping a song plays it; the rest of the album follows.
struct TrackListScreen: View {
    let item: LibraryItem
    @ObservedObject var loader: TrackListLoader
    var onPlay: (AlbumTrack) -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold))
                        .padding(12).background(.black.opacity(0.3), in: Circle())
                }
                Spacer()
            }
            .foregroundStyle(.white).padding(16)
            content
        }
        .font(VenusType.text(17))
    }

    @ViewBuilder private var content: some View {
        switch loader.phase {
        case .idle, .loading:
            VStack(spacing: 10) { ProgressView().tint(.white); Text("Loading “\(item.title)”…").foregroundStyle(.white.opacity(0.85)) }
                .frame(maxHeight: .infinity)
        case .failed:
            VStack(spacing: 10) {
                Text("Couldn't read the songs on this one.").foregroundStyle(.white.opacity(0.85))
                Button("Try again") { loader.load(item) }.buttonStyle(.borderedProminent)
            }.frame(maxHeight: .infinity)
        case .loaded:
            if let detail = loader.detail { list(detail) }
        }
    }

    private func list(_ detail: AlbumDetail) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    CoverImage(item: LibraryItem(id: item.id, title: item.title, subtitle: "",
                                                 artworkURL: detail.coverURL ?? item.artworkURL, kind: item.kind))
                        .frame(width: 150, height: 150).clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(detail.title.isEmpty ? item.title : detail.title).font(VenusType.display(26)).lineLimit(2)
                        Text("\(detail.tracks.count) songs").font(VenusType.text(14)).opacity(0.8)
                        if let first = detail.tracks.first {
                            Button { onPlay(first) } label: {
                                Label("Play all", systemImage: "play.fill").font(VenusType.text(15, strong: true))
                                    .padding(.horizontal, 18).padding(.vertical, 10).background(.white, in: Capsule()).foregroundStyle(.black)
                            }
                        }
                    }
                    .foregroundStyle(.white)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24).padding(.bottom, 16)

                ForEach(Array(detail.tracks.enumerated()), id: \.element.id) { offset, track in
                    Button { onPlay(track) } label: { row(track, fallbackNumber: offset + 1) }.buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
    }

    private func row(_ track: AlbumTrack, fallbackNumber: Int) -> some View {
        HStack(spacing: 14) {
            Text(track.number ?? "\(fallbackNumber)").font(VenusType.text(14, strong: true)).opacity(0.7)
                .frame(width: 30, alignment: .trailing)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title).font(VenusType.text(16, strong: true)).lineLimit(1)
                if !track.subtitle.isEmpty { Text(track.subtitle).font(VenusType.text(13)).opacity(0.75).lineLimit(1) }
            }
            Spacer(minLength: 8)
            Text(track.duration).font(VenusType.text(13)).opacity(0.7)
        }
        .foregroundStyle(.white).padding(.horizontal, 24).padding(.vertical, 10).contentShape(Rectangle())
    }
}
