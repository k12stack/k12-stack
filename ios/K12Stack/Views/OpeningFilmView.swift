import AVFoundation
import SwiftUI
import UIKit
import K12StackCore

/// The five-second opening film, made in Blender from K12 Stack's own mark (`ios/OpeningFilm/README.md`): loose
/// glass blocks lock into one stack, light runs out over the ground, students from kindergarten to graduate stand
/// on top of it, and the name rises. Invest in students, not systems.
///
/// It never holds anything up. The app loads underneath it, a tap ends it, VoiceOver never sees it or touches it,
/// and it gives way at once when the person came in for something. Reduce Motion, or auto-play turned off, shows
/// its last picture for a moment instead. The film has no sound track. It ships inside the app, so nothing is
/// downloaded. The first play after a restart can take a moment to start, so its night shows at once and the film's
/// five seconds count from its first picture; if it can't start at all, the opening drawn in code (`OpeningView`)
/// plays instead.
struct OpeningFilmView: View {
    /// `.film`, or `.still` for the last picture alone.
    let style: OpeningStyle
    /// When it began. A time still to come holds the plain backdrop until then.
    let started: Date
    /// The app has finished loading, so the last picture may fade.
    var ready: Bool = true
    var onFinish: () -> Void
    /// The person tapped: go straight to the app.
    var onSkip: () -> Void
    /// The film could not start in time.
    var onUnplayable: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var film = OpeningFilm()
    /// The opening has begun, so the backdrop may give way to the film's night.
    @State private var nightFell = false
    /// When the film's first picture came up. The opening is timed from here, so a slow start cuts nothing off.
    @State private var firstPicture: Date?
    /// When the app finished loading.
    @State private var readyOn: Date?

    private var zero: Date { firstPicture ?? started }
    /// When the app finished loading, in seconds after the opening began.
    private var readyAt: TimeInterval? { readyOn.map { max(0, $0.timeIntervalSince(zero)) } }

    /// What the end of the opening hangs on.
    private struct Ending: Equatable {
        var zero: Date
        var readyAt: TimeInterval?
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let leaving = OpeningBeats.at(timeline.date.timeIntervalSince(zero), style: style, readyAt: readyAt).dissolve
            GeometryReader { geo in
                ZStack {
                    Backdrop()
                    night(in: geo.size)
                        .opacity(style == .still || nightFell ? 1 : 0)
                }
                // Faded as one picture, so the film's soft edges don't show while it goes.
                .compositingGroup()
                // The picture grows a little as it fades into the app; the still version only fades.
                .scaleEffect(style == .still ? 1 : 1 + 0.08 * leaving)
                .opacity(1 - leaving)
            }
            .ignoresSafeArea()
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Probe.say("opening \(Probe.r($0))") }
        }
        .allowsHitTesting(false)
        .overlay {
            // A still layer of its own takes the tap: the picture under it is redrawn with every frame.
            Color.clear
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Probe.say("tap area \(Probe.r($0))") }
                .onTapGesture(perform: onSkip)
                // With VoiceOver or Switch Control the app underneath is already in use, so touches go to it.
                .allowsHitTesting(!voiceOver && !switchControl)
        }
        .accessibilityHidden(true)
        .onChange(of: ready, initial: true) { _, isReady in
            if isReady, readyOn == nil { readyOn = .now }
        }
        .task {
            // Not begun yet (the app is in the background): nothing to load.
            guard style == .film, started.timeIntervalSinceNow < 1 else { return }
            withAnimation(.easeOut(duration: 0.2)) { nightFell = true }
            if await film.start(within: OpeningPlan.filmPatience) {
                let played = film.player.currentTime().seconds
                withAnimation(.easeOut(duration: 0.15)) { firstPicture = Date.now.addingTimeInterval(-played) }
                Probe.say("first picture at \(played)"); Probe.mark()
            } else if !Task.isCancelled {
                onUnplayable()
            }
        }
        .task(id: Ending(zero: zero, readyAt: readyAt)) {
            // Wait for the end, which moves earlier once the app is ready.
            let wait = zero.addingTimeInterval(OpeningPlan.ends(style, readyAt: readyAt)).timeIntervalSinceNow
            guard wait < 3600 else { return }
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if !Task.isCancelled { onFinish() }
        }
        .onDisappear { film.stop() }
    }

    /// The film where it belongs on this screen, its edges melting into the same night when it stops short of them.
    private func night(in size: CGSize) -> some View {
        let frame = OpeningFilmFrame.fitting(width: size.width, height: size.height)
        return ZStack {
            LinearGradient(stops: Self.nightSky, startPoint: .top, endPoint: .bottom)
            Group {
                if style == .still {
                    Image("OpeningStill").resizable()
                } else {
                    FilmLayer(player: film.player)
                        .opacity(firstPicture == nil ? 0 : 1)
                }
            }
            .frame(width: frame.width, height: frame.height)
            .mask(LinearGradient(stops: Self.edge(soft: frame.softSides), startPoint: .leading, endPoint: .trailing))
            .mask(LinearGradient(stops: Self.edge(soft: frame.softEnds), startPoint: .top, endPoint: .bottom))
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private static func edge(soft: Bool) -> [Gradient.Stop] {
        let outer: Color = soft ? .clear : .black
        return [.init(color: outer, location: 0), .init(color: .black, location: 0.16),
                .init(color: .black, location: 0.84), .init(color: outer, location: 1)]
    }

    /// The night around the film, read from the film's own edges.
    private static let nightSky: [Gradient.Stop] = [
        .init(color: Color(red: 0.012, green: 0.034, blue: 0.106), location: 0),
        .init(color: Color(red: 0.010, green: 0.029, blue: 0.092), location: 0.2),
        .init(color: Color(red: 0.002, green: 0.010, blue: 0.043), location: 0.75),
        .init(color: Color(red: 0.000, green: 0.002, blue: 0.006), location: 1),
    ]
}

/// The film and its player. One is made each time the opening plays and let go when it ends.
@MainActor
final class OpeningFilm {
    /// The film inside the app, or nil when a build left it out.
    static let file: URL? = Bundle.main.url(forResource: "OpeningFilm", withExtension: "mp4")

    lazy var player = AVPlayer()

    /// Starts the film. False when its first picture is not ready within `patience` seconds.
    func start(within patience: TimeInterval) async -> Bool {
        guard let file = Self.file else { return false }
        // The film has no sound track; muted as well, so it can never touch the person's music or a speaker nearby.
        player.isMuted = true
        player.allowsExternalPlayback = false
        player.preventsDisplaySleepDuringVideoPlayback = false
        // At its end the last picture stays up until the opening fades.
        player.actionAtItemEnd = .pause
        let item = AVPlayerItem(url: file)
        player.replaceCurrentItem(with: item)
        player.play()
        let deadline = Date.now.addingTimeInterval(patience)
        while Date.now < deadline, !Task.isCancelled {
            if item.status == .failed { return false }
            if item.status == .readyToPlay, player.currentTime().seconds > 0 { return true }
            try? await Task.sleep(for: .milliseconds(15))
        }
        return false
    }

    /// Paused where it is, not emptied, so the picture stays whole while it fades after a tap.
    func stop() {
        player.pause()
    }
}

/// The film's picture, with no controls.
private struct FilmLayer: UIViewRepresentable {
    let player: AVPlayer

    final class PlayerView: UIView, ProbedPlayer {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer? { layer as? AVPlayerLayer }
    }

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.isUserInteractionEnabled = false
        view.playerLayer?.videoGravity = .resizeAspectFill
        view.playerLayer?.player = player
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {}
}

#Preview("Opening film") {
    OpeningFilmView(style: .film, started: .now, onFinish: {}, onSkip: {}, onUnplayable: {})
}

#Preview("Opening, Reduce Motion") {
    OpeningFilmView(style: .still, started: .now, onFinish: {}, onSkip: {}, onUnplayable: {})
}
