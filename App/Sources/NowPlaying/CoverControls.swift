import AVFAudio
import SwiftUI
import YTMCore
import YTMPlayback

/// The pager's artwork page as a full-width cover with its controls laid over the fade: title, a line of the lyrics,
/// a thick bar, three big glyphs, and a row of shortcuts above the name of where the sound is going.
struct CoverControls: View {
    let track: Track
    let open: (PanelTab) -> Void

    var body: some View {
        VStack(spacing: 0) {
            CoverTitle(track: track, open: open)
            if !track.isEpisode {
                LyricPreview(open: open)
                    .padding(.top, 20)
            }
            Scrubber(thickness: 8)
                .padding(.top, 12)
            CoverTransport()
                .padding(.top, 8)
            CoverShortcuts(track: track, open: open)
            OutputName()
                .padding(.top, 6)
                .padding(.bottom, 4)
        }
        .padding(.horizontal, NowPlayingScreen.padding)
    }
}

/// The handle at the top, in place of the bar; a pull down or a tap closes the screen.
struct CoverGrabber: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button { dismiss() } label: {
            Capsule()
                .fill(.white.opacity(0.4))
                .frame(width: 40, height: 5)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

/// A translucent circle behind a glyph, as on the title's right
private struct DiscButton<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(width: 50, height: 50)
            .background(Circle().fill(theme.ink.opacity(0.18)))
            .contentShape(Circle())
    }
}

private struct CoverTitle: View {
    let track: Track
    let open: (PanelTab) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Button { app.openAlbum(of: track) } label: {
                    Text(track.title)
                        .scaledFont(24, weight: .bold)
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                }
                .disabled(track.album == nil)
                Button { app.openArtist(of: track) } label: {
                    Text(track.artistNames)
                        .scaledFont(22, weight: .semibold)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                }
                .disabled(track.firstArtistId == nil)
            }
            .buttonStyle(PressScale(scale: 0.98))
            .frame(maxWidth: .infinity, alignment: .leading)
            if app.isSignedIn {
                let liked = app.player.rating == .like
                Button { app.rate(track, .like) } label: {
                    DiscButton {
                        Image(systemName: liked ? "heart.fill" : "heart")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(theme.text)
                    }
                }
                .buttonStyle(PressScale(scale: 0.92))
                .accessibilityLabel("Like")
                .accessibilityAddTraits(liked ? .isSelected : [])
            }
            PlayerMoreMenu(track: track, open: open, showsModes: true) {
                DiscButton {
                    IconView(icon: .more, size: 24, colour: theme.text)
                }
            }
            .accessibilityLabel("More options")
        }
    }
}

/// The line being sung, which opens the lyrics.
private struct LyricPreview: View {
    let open: (PanelTab) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @State private var current: Int?

    var body: some View {
        let player = app.player
        Button { open(.lyrics) } label: {
            HStack(spacing: 8) {
                Text(verbatim: text)
                    .scaledFont(19, weight: .semibold)
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                IconView(icon: .chevron, size: 22, colour: theme.textSecondary)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale(scale: 0.98))
        .accessibilityLabel("Lyrics")
        .background {
            if case .loaded(let lyrics) = player.lyrics, lyrics.isSynced {
                LyricClock(lyrics: lyrics, offset: player.lyricsPick.seconds) { current = $0 }
            }
        }
        // Each song starts without a line
        .id(player.current?.id)
    }

    private var text: String {
        guard case .loaded(let lyrics) = app.player.lyrics else { return String(localized: "Lyrics") }
        let lines = lyrics.lines
        if let current, lines.indices.contains(current) {
            let line = lines[current]
            return line.isEmpty ? "\u{266A}" : line
        }
        // Unsynced lyrics have no line being sung
        return lyrics.isSynced ? "\u{266A}" : lines.first(where: { !$0.isEmpty }) ?? String(localized: "Lyrics")
    }
}

/// Previous, play and next, as plain glyphs; shuffle and repeat are in the title's menu.
private struct CoverTransport: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    var body: some View {
        let player = app.player
        HStack {
            Spacer()
            IconButton(icon: .previous, size: 88, iconSize: 46, colour: theme.text, feedback: .skip) { player.previous() }
                .accessibilityLabel("Previous")
            Spacer()
            ZStack {
                if player.isBuffering {
                    Spinner(size: 44)
                } else {
                    IconButton(
                        icon: player.isPlaying ? .pause : .play, size: 88, iconSize: 58, colour: theme.text, feedback: .play
                    ) { player.togglePlayPause() }
                    .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                }
            }
            .frame(width: 88, height: 88)
            Spacer()
            IconButton(icon: .next, size: 88, iconSize: 46, colour: theme.text, feedback: .skip) { player.next() }
                .accessibilityLabel("Next")
            Spacer()
        }
    }
}

/// Lyrics on the left, the queue on the right, and in a capsule between them the output, the artist and the album.
private struct CoverShortcuts: View {
    let track: Track
    let open: (PanelTab) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            if track.isEpisode {
                Color.clear.frame(width: 56, height: 44)
            } else {
                glyph("quote.bubble", label: PlayerAction.lyrics.name) { open(.lyrics) }
            }
            Spacer()
            HStack(spacing: 0) {
                glyph("headphones", label: "AirPlay") {}
                    .overlay { RoutePicker() }
                divider
                glyph("person.fill", label: PlayerAction.goToArtist.name) { app.openArtist(of: track) }
                    .disabled(track.firstArtistId == nil)
                divider
                glyph("opticaldisc.fill", label: PlayerAction.goToAlbum.name) { app.openAlbum(of: track) }
                    .disabled(track.album == nil || track.isEpisode)
            }
            .background(Capsule().fill(theme.ink.opacity(0.16)))
            Spacer()
            glyph("list.bullet", label: PlayerAction.upNext.name) { open(.upNext) }
        }
        .frame(minHeight: 56)
    }

    private var divider: some View {
        Rectangle().fill(theme.ink.opacity(0.14)).frame(width: 1, height: 44)
    }

    private func glyph(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 64, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScale(scale: 0.9))
        .accessibilityLabel(label)
    }
}

/// Where the sound goes: this phone's name, or the AirPlay or Bluetooth output's.
private struct OutputName: View {
    @Environment(\.theme) private var theme
    @State private var name = OutputName.current()

    var body: some View {
        Text(verbatim: name)
            .scaledFont(15, weight: .semibold)
            .foregroundStyle(theme.textSecondary)
            .lineLimit(1)
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { _ in
                name = Self.current()
            }
    }

    @MainActor
    private static func current() -> String {
        guard let output = AVAudioSession.sharedInstance().currentRoute.outputs.first else { return UIDevice.current.name }
        switch output.portType {
        case .builtInSpeaker, .builtInReceiver: return UIDevice.current.name
        default: return output.portName
        }
    }
}

/// The player's "…" menu, with shuffle and repeat added where they have no buttons of their own.
struct PlayerMoreMenu<Label: View>: View {
    let track: Track
    let open: (PanelTab) -> Void
    var showsModes = false
    @ViewBuilder let label: Label

    @Environment(AppModel.self) private var app

    var body: some View {
        Menu {
            if showsModes {
                let settings = app.settings.value
                toggle("Shuffle", on: settings.shuffle != .off) { app.player.cycleShuffle() }
                toggle("Repeat", on: settings.repeatMode != .off) { app.player.cycleRepeat() }
            }
            ForEach(PlayerAction.allCases.filter { !app.playerButtons.contains($0) }, id: \.self) { item($0) }
            TrackDownloadItem(track: track)
            if track.isEpisode, track.showId != nil {
                let player = app.player
                Picker("Speed for this podcast", selection: Binding(get: { player.speed }, set: { player.setShowSpeed($0) })) {
                    ForEach(Settings.speeds, id: \.self) { Text(verbatim: $0.formatted() + "×").tag($0) }
                }
                .pickerStyle(.menu)
            }
        } label: {
            label
        }
    }

    private func toggle(_ title: LocalizedStringKey, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if on {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    @ViewBuilder
    private func item(_ action: PlayerAction) -> some View {
        switch action {
        case .sleepTimer: SleepTimerMenu(inMenu: true)
        // A menu can't hold a route picker
        case .airPlay: EmptyView()
        case .lyrics: Button(action.name) { open(.lyrics) }
        case .upNext: Button(action.name) { open(.upNext) }
        case .saveToPlaylist: if app.isSignedIn { Button(action.name) { app.addToPlaylist(track) } }
        case .pin: PinItem(card: Card(song: track))
        case .bestPart: BestPartButton(inMenu: true)
        case .goToArtist:
            if track.isEpisode {
                PodcastLink(episode: track)
            } else {
                Button(action.name) { app.openArtist(of: track) }.disabled(track.firstArtistId == nil)
            }
        case .goToAlbum:
            if !track.isEpisode { Button(action.name) { app.openAlbum(of: track) }.disabled(track.album == nil) }
        case .copyLink: Button(action.name) { app.copyLink(track.link) }
        case .share: Button(action.name) { app.share(track.link, title: track.title) }
        case .block: if let artist = track.artists.first { BlockItem(artist: artist) }
        }
    }
}
