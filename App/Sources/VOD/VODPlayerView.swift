import SwiftUI
import UIKit
import MinuitCore

/// Lecteur plein écran des films et épisodes.
///
/// Siri Remote :
///  Clic central ou Lecture/Pause : pause / reprise
///  ◀ / ▶ : −10 s / +10 s     maintenus : retour / avance rapides, de plus en plus vite
///  ▲ : informations     ▼ : audio et sous-titres
///  Retour : ferme le panneau, masque les informations, puis quitte (position enregistrée).
final class VODPlayerViewController: UIViewController {
    private let controller: VODPlayerController
    private let onDismiss: () -> Void
    private var overlay: UIHostingController<VODPlayerOverlay>!
    private var observing = true
    private var holdTask: Task<Void, Never>?

    init(controller: VODPlayerController, onDismiss: @escaping () -> Void) {
        self.controller = controller
        self.onDismiss = onDismiss
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non pris en charge") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let host = controller.hostView
        host.frame = view.bounds
        host.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host)

        overlay = UIHostingController(rootView: VODPlayerOverlay(controller: controller, close: { [weak self] in self?.dismissPlayer() }))
        overlay.view.backgroundColor = .clear
        addChild(overlay)
        overlay.view.frame = view.bounds
        overlay.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(overlay.view)
        overlay.didMove(toParent: self)

        controller.onFinished = { [weak self] in self?.dismissPlayer() }
        observeOverlay()
        controller.start()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
        DiagnosticsLog.shared.log(.info, "vod", "Lecteur affiché")
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        observing = false
    }

    override var canBecomeFirstResponder: Bool { true }

    // MARK: Focus

    private func observeOverlay() {
        guard observing else { return }
        withObservationTracking {
            _ = controller.needsInteractiveOverlay
        } onChange: { [weak self] in
            let target = self
            DispatchQueue.main.async {
                target?.overlayDidChange()
                target?.observeOverlay()
            }
        }
        overlayDidChange()
    }

    private func overlayDidChange() {
        overlay.view.isUserInteractionEnabled = controller.needsInteractiveOverlay
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
        if !controller.needsInteractiveOverlay { becomeFirstResponder() }
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        controller.needsInteractiveOverlay ? [overlay] : []
    }

    // MARK: Télécommande

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard !controller.needsInteractiveOverlay, let press = presses.first else {
            super.pressesBegan(presses, with: event)
            return
        }
        switch press.type {
        case .leftArrow, .rightArrow:
            let forward = press.type == .rightArrow
            holdTask?.cancel()
            holdTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard let self, !Task.isCancelled else { return }
                self.controller.startShuttle(forward: forward)
            }
        case .upArrow, .downArrow, .menu, .playPause, .select:
            break
        default:
            super.pressesBegan(presses, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard let press = presses.first else {
            super.pressesEnded(presses, with: event)
            return
        }
        if controller.needsInteractiveOverlay {
            if press.type == .menu {
                if controller.panel != .none {
                    controller.panel = .none
                } else if controller.nextCountdown != nil {
                    controller.cancelNext()
                } else {
                    dismissPlayer()
                }
                return
            }
            super.pressesEnded(presses, with: event)
            return
        }
        switch press.type {
        case .leftArrow, .rightArrow:
            holdTask?.cancel()
            holdTask = nil
            if controller.isShuttling {
                controller.stopShuttle()
            } else {
                controller.skip(by: press.type == .rightArrow ? 10 : -10)
            }
        case .select, .playPause:
            if controller.isShuttling { controller.stopShuttle() } else { controller.togglePlayPause() }
        case .upArrow:
            controller.showChrome()
        case .downArrow:
            controller.panel = .tracks
            controller.showChrome()
        case .menu:
            if controller.chromeVisible && !controller.isPaused && controller.phase == .playing {
                controller.chromeVisible = false
            } else {
                dismissPlayer()
            }
        default:
            super.pressesEnded(presses, with: event)
        }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        holdTask?.cancel()
        holdTask = nil
        if controller.isShuttling { controller.stopShuttle() }
        super.pressesCancelled(presses, with: event)
    }

    private func dismissPlayer() {
        guard observing else { return }
        observing = false
        controller.close()
        onDismiss()
    }
}

/// Pont SwiftUI → lecteur UIKit.
struct VODPlayerScreen: UIViewControllerRepresentable {
    let app: AppModel
    let item: VODPlayItem
    let onDismiss: () -> Void

    func makeUIViewController(context: Context) -> VODPlayerViewController {
        VODPlayerViewController(controller: VODPlayerController(item: item, app: app), onDismiss: onDismiss)
    }

    func updateUIViewController(_ controller: VODPlayerViewController, context: Context) {}
}

// MARK: - Surcouche

struct VODPlayerOverlay: View {
    let controller: VODPlayerController
    let close: () -> Void

    var body: some View {
        ZStack {
            // Repère des tests d'interface : présent tant que le lecteur est affiché.
            Color.clear
                .accessibilityElement()
                .accessibilityLabel("Lecteur")
                .accessibilityIdentifier("vod-player")
            SubtitleLayer(cues: controller.cues, raised: controller.chromeVisible)
            if controller.phase == .loading || (controller.isBuffering && controller.scrubTarget == nil) {
                ProgressView().tint(Theme.Palette.textPrimary).scaleEffect(1.6)
            }
            if controller.chromeVisible || controller.isPaused || controller.scrubTarget != nil {
                VODChrome(controller: controller)
                    .transition(.opacity)
            }
            if let toast = controller.toast { PlayerToast(text: toast) }
            if controller.panel == .tracks {
                VODTracksPanel(controller: controller)
                    .transition(.move(edge: .trailing))
            }
            if let countdown = controller.nextCountdown, let next = controller.nextItem {
                VODNextCard(controller: controller, next: next, countdown: countdown)
            }
            if case .failed(let message) = controller.phase {
                PlayerFailure(message: message) {
                    Button("Réessayer") { controller.retry() }
                    Button("Fermer", action: close)
                }
            }
        }
        .animation(Theme.Motion.standard, value: controller.chromeVisible)
        .animation(Theme.Motion.standard, value: controller.panel)
        .ignoresSafeArea()
    }
}

/// Bandeau du bas, comme dans le lecteur du direct : épisode et état, titre, progression.
private struct VODChrome: View {
    let controller: VODPlayerController

    var body: some View {
        PlayerPanel {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 20) {
                        DottedLine(parts: [controller.item.subtitle, state].compactMap { $0 })
                        Spacer(minLength: 20)
                        if let end = controller.endTime {
                            Text("Fin à \(end.clockText)").font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary).fixedSize()
                        }
                    }
                    .frame(height: 44)
                    PlayerTitle(text: controller.item.title, width: 1760)
                    HStack(spacing: 32) {
                        Text(VODFormat.clock(controller.displayedPosition))
                        ProgressLine(progress: controller.duration > 0 ? controller.displayedPosition / controller.duration : 0,
                                     knob: controller.scrubTarget != nil ? 36 : 30)
                        if controller.duration > 0 {
                            Text("−" + VODFormat.clock(controller.duration - controller.displayedPosition))
                        }
                    }
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                    .frame(height: 36).padding(.top, 16)
                }
            }
            Text("◀\u{FE0E} ▶\u{FE0E} : 10 s · maintenir : avance rapide · ▼ : audio et sous-titres")
                .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary).padding(.top, 20)
        }
        .allowsHitTesting(false)
    }

    private var state: String {
        if let rate = controller.shuttleRate { return (rate > 0 ? "Avance" : "Retour") + " ×\(Int(abs(rate) / 10))" }
        return controller.isPaused ? "En pause" : "Lecture"
    }
}

/// Sous-titres dessinés par Minuit (moteur AetherEngine) : texte ou images PGS/DVB.
private struct SubtitleLayer: View {
    let cues: [DisplayCue]
    /// Remontés quand les informations sont affichées, pour ne pas les masquer.
    let raised: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(cues) { cue in
                    switch cue.body {
                    case .text(let text, let italic):
                        Text(text)
                            .font(Theme.Typeface.font(.semibold, 46))
                            .italic(italic)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .shadow(color: .black, radius: 2)
                            .shadow(color: .black.opacity(0.8), radius: 6, y: 2)
                            .frame(maxWidth: geo.size.width * 0.85)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: cue.top ? .top : .bottom)
                            .padding(.bottom, cue.top ? 0 : geo.size.height * (raised ? 0.34 : 0.08))
                            .padding(.top, cue.top ? geo.size.height * 0.06 : 0)
                    case .image(let image, let rect, let canvas):
                        let cw = canvas.width > 0 ? canvas.width : 1920
                        let ch = canvas.height > 0 ? canvas.height : 1080
                        let scale = min(geo.size.width / cw, geo.size.height / ch)
                        let ox = (geo.size.width - cw * scale) / 2
                        let oy = (geo.size.height - ch * scale) / 2
                        let height = rect.height * scale
                        let y = oy + rect.midY * scale
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .frame(width: rect.width * scale, height: height)
                            // Bandeau affiché : l'image remonte juste au-dessus.
                            .position(x: ox + rect.midX * scale, y: raised ? min(y, geo.size.height * 0.66 - height / 2) : y)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
    }
}

private struct VODTracksPanel: View {
    let controller: VODPlayerController

    var body: some View {
        SidePanel(edge: .trailing, width: 800) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    PanelSection(title: "Audio")
                    if controller.audioTracks.isEmpty {
                        Text("Piste unique").font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary).padding(.leading, 28)
                    }
                    ForEach(controller.audioTracks) { track in
                        TrackRow(title: track.title, isSelected: track.isSelected) { controller.selectAudio(track.id) }
                    }
                    PanelSection(title: "Sous-titres").padding(.top, 40)
                    TrackRow(title: "Désactivés", isSelected: !controller.subtitleTracks.contains(where: \.isSelected)) { controller.selectSubtitle(nil) }
                    ForEach(controller.subtitleTracks) { track in
                        TrackRow(title: track.title, isSelected: track.isSelected) { controller.selectSubtitle(track.id) }
                    }
                }
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct VODNextCard: View {
    let controller: VODPlayerController
    let next: VODPlayItem
    let countdown: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Épisode suivant dans \(countdown) s").font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
            Text(next.subtitle ?? next.title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary).lineLimit(2)
            HStack(spacing: 16) {
                Button { controller.playNext() } label: { Label("Lire maintenant", systemImage: "play.fill") }
                Button("Fermer") { controller.cancelNext() }
            }
            .buttonStyle(ActionButtonStyle())
            .padding(.top, 20)
        }
        .padding(40)
        .frame(width: 800, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 28).fill(Theme.Palette.background.opacity(0.94)))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, Theme.Metrics.safeHorizontal)
        .padding(.bottom, Theme.Metrics.safeVertical)
    }
}
