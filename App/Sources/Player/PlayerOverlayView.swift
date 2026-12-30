import SwiftUI
import MinuitCore

/// Surcouche du lecteur :
/// - bandeau fondu dans le bas de l'image : chaîne, programme, progression, puis les boutons (mode commandes) ;
/// - panneaux latéraux presque opaques : chaînes, programmes, audio et informations.
struct PlayerOverlayView: View {
    let app: AppModel
    @Bindable var controller: PlaybackController

    var body: some View {
        ZStack {
            stateLayer
            if controller.isLive && (controller.panel == .controls || (controller.bannerVisible && controller.panel == .none)) {
                LiveChrome(app: app, controller: controller, showsControls: controller.panel == .controls)
                    .transition(.opacity)
            }
            switch controller.panel {
            case .channels:
                ChannelPanel(app: app, controller: controller)
                    .transition(.move(edge: .leading))
            case .programmes:
                ProgrammePanel(app: app, controller: controller)
                    .transition(.move(edge: .trailing))
            case .transport:
                TransportPanel(controller: controller)
                    .transition(.opacity)
            case .tracks:
                TracksPanel(controller: controller)
                    .transition(.move(edge: .trailing))
            case .none, .controls:
                EmptyView()
            }
            if let toast = controller.toast { PlayerToast(text: toast) }
        }
        .animation(Theme.Motion.standard, value: controller.panel)
        .animation(Theme.Motion.standard, value: controller.bannerVisible)
        .animation(Theme.Motion.standard, value: controller.toast)
    }

    @ViewBuilder private var stateLayer: some View {
        switch controller.phase {
        case .tuning, .resolvingArchive:
            TuningView(title: controller.phase == .resolvingArchive ? "Vérification de l'archive…" : nil,
                       channel: controller.displayedChannel.flatMap { app.library.channel($0) })
        case .recovering(let message):
            TuningView(title: message, channel: controller.displayedChannel.flatMap { app.library.channel($0) })
        case .waitingForNetwork:
            TuningView(title: "En attente du réseau…", channel: nil)
        case .failed(let message):
            PlayerFailure(message: message, detail: controller.failureDetail) {
                Button("Réessayer") { controller.retry() }
                Button("Autres chaînes") { controller.panel = .channels }
                // « Réseau ou fournisseur ? » : le panneau Informations mesure les trois.
                Button("Tester la connexion") { controller.panel = .tracks }
            }
        case .idle, .playing:
            if controller.isBuffering {
                VStack(spacing: 24) {
                    ProgressView().scaleEffect(1.4).tint(Theme.Palette.textPrimary)
                    if controller.isReconnecting { PlayerNotice(text: "Reconnexion au fournisseur…") }
                }
            }
        }
    }
}

// MARK: - Éléments communs aux deux lecteurs

/// Bandeau au bas de l'écran, fondu dans l'image.
struct PlayerPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, Theme.Metrics.safeHorizontal)
                .padding(.top, 200)
                .padding(.bottom, Theme.Metrics.safeVertical)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    LinearGradient(stops: [.init(color: Theme.Palette.background.opacity(0), location: 0),
                                           .init(color: Theme.Palette.background.opacity(0.8), location: 0.45),
                                           .init(color: Theme.Palette.background.opacity(0.96), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
        .ignoresSafeArea()
    }
}

/// Titre du programme ou du film dans un lecteur.
struct PlayerTitle: View {
    let text: String
    var width: CGFloat = 1160

    var body: some View {
        TitleText(text: text, size: 72, lineHeight: 80, width: width, maxLines: 1, minSize: 48)
    }
}

/// Panneau latéral, sur toute la hauteur.
struct SidePanel<Content: View>: View {
    let edge: HorizontalEdge
    let width: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.top, Theme.Metrics.safeVertical)
            .padding(edge == .leading ? .leading : .trailing, Theme.Metrics.safeHorizontal - 28)
            .padding(edge == .leading ? .trailing : .leading, 28)
            .frame(width: width)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Theme.Palette.background.opacity(0.94))
            .frame(maxWidth: .infinity, alignment: edge == .leading ? .leading : .trailing)
            .ignoresSafeArea()
    }
}

/// Court message posé sur la vidéo.
struct PlayerNotice: View {
    let text: String

    var body: some View {
        Text(text).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
            .padding(.horizontal, 32).frame(height: 72)
            .background(Capsule().fill(Theme.Palette.background.opacity(0.9)))
    }
}

struct PlayerToast: View {
    let text: String

    var body: some View {
        PlayerNotice(text: text)
            .padding(.top, Theme.Metrics.safeVertical)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .transition(.opacity)
    }
}

/// Lecture impossible : message, détail technique, actions.
struct PlayerFailure<Actions: View>: View {
    let message: String
    var detail: String?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 48) {
            VStack(spacing: 24) {
                Text(message).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                if let detail, !detail.isEmpty {
                    Text(detail).font(.system(size: 24, design: .monospaced))
                        .foregroundStyle(Theme.Palette.textSecondary).lineLimit(3)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 1300)
            HStack(spacing: 24) { actions }.buttonStyle(ActionButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .ignoresSafeArea()
    }
}

private struct TuningView: View {
    var title: String?
    var channel: Channel?

    var body: some View {
        VStack(spacing: 32) {
            if let channel { ChannelLogoView(channel: channel, size: CGSize(width: 320, height: 140)) }
            ProgressView().tint(Theme.Palette.textPrimary)
            if let title {
                Text(title).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
            }
        }
        .padding(48)
    }
}

// MARK: - Habillage du direct (bandeau + commandes)

private struct LiveChrome: View {
    let app: AppModel
    let controller: PlaybackController
    let showsControls: Bool

    var body: some View {
        // Chaque seconde pendant une pause : le retard sur le direct défile.
        TimelineView(.periodic(from: .now, by: controller.isPaused ? 1 : 15)) { context in
            if let id = controller.displayedChannel, let channel = app.library.channel(id) {
                let delay = controller.liveDelay(at: context.date)
                // Programme à la position regardée (en retard après une pause), pas à l'heure murale.
                let watched = context.date.addingTimeInterval(-delay)
                let (current, next) = app.epg.nowNext(channel.id, at: watched)
                PlayerPanel {
                    HStack(spacing: 20) {
                        DottedLine(parts: line(channel, delay: delay))
                        if app.isFavorite(channel.id) {
                            Image(systemName: "star.fill").font(.system(size: 26)).foregroundStyle(Theme.Palette.textPrimary)
                                .accessibilityLabel("Favori")
                        }
                        Spacer(minLength: 20)
                        Text(context.date.clockText).font(Theme.Typeface.button.monospacedDigit())
                            .foregroundStyle(Theme.Palette.textPrimary).fixedSize()
                    }
                    .frame(height: 44)
                    HStack(alignment: .lastTextBaseline, spacing: 24) {
                        PlayerTitle(text: current?.title ?? "Programme non communiqué")
                        Spacer(minLength: 0)
                        if let next {
                            Text("Ensuite à \(next.start.clockText) · \(next.title)").font(Theme.Typeface.meta)
                                .foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
                        }
                    }
                    if let current {
                        HStack(alignment: .top, spacing: 32) {
                            Text(current.start.clockText).frame(height: 36)
                            LiveProgressBar(programme: current, watched: watched, live: context.date)
                            Text(current.end.clockText).frame(height: 36)
                        }
                        .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.top, 16)
                    }
                    if showsControls {
                        ControlButtons(app: app, controller: controller).padding(.top, 32)
                    } else {
                        Text(remoteHint(delayed: delay >= 1)).font(Theme.Typeface.meta)
                            .foregroundStyle(Theme.Palette.textSecondary).lineLimit(1).padding(.top, 20)
                    }
                }
                .onAppear { app.epg.ensureFresh([channel.id]) }
            }
        }
        .ignoresSafeArea()
    }

    /// « 7 · Sève 7 », état (direct, pause, retard), qualité, catégorie.
    private func line(_ channel: Channel, delay: TimeInterval) -> [String] {
        let name = [channel.number.map(String.init), app.displayName(channel)].compactMap { $0 }.joined(separator: " · ")
        let late = LiveDelayClock.label(delay)
        let state = controller.isPaused ? "En pause" : (late == nil ? "En direct" : "En différé")
        let category = channel.categoryIDs.first.flatMap { id in app.library.categories.first { $0.id == id }?.name }
        return [name, [state, late].compactMap { $0 }.joined(separator: " "),
                QualityBadge.parse(channel.name)?.rawValue, category].compactMap { $0 }
    }

    /// Rappel discret des gestes utiles dans l'état courant.
    private func remoteHint(delayed: Bool) -> String {
        if controller.isPaused { return "Lecture/Pause : reprendre · Retour : revenir au direct" }
        if delayed { return "Retour : revenir au direct · Clic : commandes" }
        return "▲▼ Zapper · ◀\u{FE0E} Chaînes · ▶\u{FE0E} Programmes · Clic : commandes"
    }
}

/// Progression du programme : partie regardée, partie en mémoire jusqu'au direct (après
/// une pause), repère du direct ; heures « vous » et « direct » sous la barre quand elles diffèrent.
private struct LiveProgressBar: View {
    let programme: Programme
    let watched: Date
    let live: Date

    var body: some View {
        let position = programme.progress(at: watched)
        let edge = programme.progress(at: live)
        let delayed = live.timeIntervalSince(watched) >= 1
        VStack(spacing: 0) {
            ProgressLine(progress: position, knob: 30)
                .background {
                    if delayed {
                        // Visible au-delà du curseur : ce qui est déjà en mémoire.
                        GeometryReader { proxy in
                            Capsule().fill(Theme.Palette.textSecondary)
                                .frame(width: proxy.size.width * edge, height: 12)
                                .frame(maxHeight: .infinity)
                        }
                    }
                }
                .frame(height: 36)
            if delayed {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    ZStack(alignment: .leading) {
                        Text("\(watched.clockText) vous").foregroundStyle(Theme.Palette.textPrimary)
                            .fixedSize().offset(x: min(width - 300, max(0, width * position - 60)))
                        Text("\(live.clockText) direct").foregroundStyle(Theme.Palette.textSecondary)
                            .fixedSize().offset(x: min(width - 140, max(width * position + 90, width * edge - 40)))
                    }
                    .font(Theme.Typeface.small.monospacedDigit())
                }
                .frame(height: 32)
            }
        }
    }
}

/// Boutons du lecteur, nommés, et menu « Plus ».
private struct ControlButtons: View {
    let app: AppModel
    let controller: PlaybackController

    enum Item: Hashable { case pause, channels, programmes, audio, favorite, fill, more }

    @FocusState private var focused: Item?
    @State private var menuOpen = false

    var body: some View {
        HStack(spacing: 16) {
            button(.pause, controller.isPaused ? "Lecture" : "Pause", controller.isPaused ? "play.fill" : "pause.fill") {
                controller.togglePlayPause()
            }
            button(.channels, "Chaînes", "list.bullet") { controller.panel = .channels }
            button(.programmes, "Programmes", "calendar") { controller.panel = .programmes }
            button(.audio, "Audio", "speaker.wave.2") { controller.panel = .tracks }
                .accessibilityLabel("Audio et informations")
            button(.favorite, "Favori", isFavorite ? "star.fill" : "star") {
                guard let id = controller.displayedChannel else { return }
                app.toggleFavorite(id)
                controller.showToast(app.isFavorite(id) ? "Ajoutée aux favoris" : "Retirée des favoris")
            }
            .accessibilityLabel(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
            button(.fill, "Image", controller.fillsScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
                controller.toggleFillMode()
            }
            .accessibilityLabel(controller.fillsScreen ? "Image ajustée" : "Image plein écran")
            Button("Plus") { menuOpen = true }
                .focused($focused, equals: .more)
        }
        // Pendant que le menu « Plus » est ouvert, les boutons ne prennent plus le focus mais gardent leur aspect.
        .buttonStyle(ActionButtonStyle(horizontalPadding: 24, dimsWhenDisabled: false))
        .disabled(menuOpen)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottomTrailing) {
            if menuOpen {
                MoreMenu(controller: controller, close: closeMenu)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: -112)
            }
        }
        .defaultFocus($focused, Item.pause)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if focused == nil { focused = .pause } } }
        .onExitCommand {
            if menuOpen { closeMenu() } else { controller.panel = .none }
        }
    }

    private func closeMenu() {
        menuOpen = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focused = .more }
    }

    private var isFavorite: Bool {
        controller.displayedChannel.map { app.isFavorite($0) } ?? false
    }

    private func button(_ item: Item, _ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }
            .focused($focused, equals: item)
    }
}

/// Menu « Plus », au-dessus des boutons.
private struct MoreMenu: View {
    let controller: PlaybackController
    let close: () -> Void
    @FocusState private var first: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            row("Recharger la chaîne") { controller.reloadCurrent() }
                .focused($first)
            row("Chaîne précédente") { controller.recallPreviousChannel() }
            ForEach(controller.otherVariants) { variant in
                row("Version \(PlaybackController.qualityLabel(variant))") { controller.switchVariant(to: variant.id) }
            }
            row("Fermer le menu") {}
        }
        .padding(16)
        .frame(width: 560)
        .background(RoundedRectangle(cornerRadius: Theme.Metrics.buttonRadius).fill(Theme.Palette.background))
        .overlay(RoundedRectangle(cornerRadius: Theme.Metrics.buttonRadius).strokeBorder(Theme.Palette.separator, lineWidth: 2))
        .onAppear { DispatchQueue.main.async { first = true } }
    }

    private func row(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            close()
        } label: {
            Text(title).listFont().primaryText().lineLimit(1)
        }
        .buttonStyle(RowButtonStyle(height: 80, horizontalPadding: 24))
    }
}

// MARK: - Panneau des chaînes (mini-guide)

private struct ChannelPanel: View {
    let app: AppModel
    let controller: PlaybackController
    @FocusState private var focused: ChannelID?

    var body: some View {
        let channels = app.channels(in: controller.zapContext)
        SidePanel(edge: .leading, width: 960) {
            Text(controller.zapContext.title(in: app)).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1).frame(height: 56).padding(.leading, 28).padding(.bottom, 20)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(channels) { channel in
                            Button { controller.playLive(channel.id); controller.panel = .none } label: {
                                ChannelRowContent(channel: channel, isCurrent: channel.id == controller.displayedChannel, isDetailed: true)
                            }
                            .buttonStyle(RowButtonStyle(separator: true))
                            .focused($focused, equals: channel.id)
                            .id(channel.id)
                            .onAppear { app.epg.ensureFresh([channel.id]) }
                        }
                    }
                    .padding(.bottom, Theme.Metrics.safeVertical)
                }
                .scrollIndicators(.hidden)
                .defaultFocus($focused, controller.displayedChannel)
                .onAppear {
                    guard let current = controller.displayedChannel else { return }
                    proxy.scrollTo(current, anchor: .center)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focused = current }
                }
            }
        }
        .onExitCommand { controller.panel = .none }
    }
}

// MARK: - Panneau des programmes (avant / après, replay)

private struct ProgrammePanel: View {
    let app: AppModel
    let controller: PlaybackController
    @FocusState private var focused: String?

    var body: some View {
        SidePanel(edge: .trailing, width: 1000) {
            if let id = controller.displayedChannel, let channel = app.library.channel(id) {
                Text(app.displayName(channel)).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1).frame(height: 56).padding(.leading, 28)
                Text(channel.hasAnnouncedArchive ? "Replay annoncé sur \(channel.archive?.days ?? 0) jours" : "Pas de replay annoncé")
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.leading, 28).padding(.bottom, 20)
                list(for: channel)
                    .task { await app.epg.loadDetailed(channel.id) }
            }
        }
        .onExitCommand { controller.panel = .none }
    }

    private func list(for channel: Channel) -> some View {
        let now = Date()
        let archiveDays = Double(channel.archive?.days ?? 0)
        let interval = DateInterval(start: now.addingTimeInterval(-max(archiveDays, 0.25) * 86_400), end: now.addingTimeInterval(86_400))
        let programmes = app.epg.programmes(channel.id, in: interval)
        let currentID = programmes.first { $0.isAiring(at: now) }?.id
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if programmes.isEmpty {
                        Text("Aucun programme communiqué pour cette chaîne.")
                            .font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary).padding(28)
                    }
                    ForEach(programmes) { programme in
                        let availability = CatchupEvaluator.evaluate(programme: programme, channel: channel,
                                                                     now: now.addingTimeInterval(app.session?.server.clockSkew ?? 0),
                                                                     settings: app.settings.catchup)
                        Button {
                            if availability.window != nil {
                                Task { await controller.playArchive(programme: programme) }
                            } else {
                                controller.showToast(availability.userLabel)
                            }
                        } label: {
                            ProgrammeRow(programme: programme, availability: availability, now: now)
                        }
                        .buttonStyle(RowButtonStyle(height: 88, separator: true))
                        .focused($focused, equals: programme.id)
                        .id(programme.id)
                    }
                }
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
            .defaultFocus($focused, currentID)
            .onAppear {
                guard let currentID else { return }
                proxy.scrollTo(currentID, anchor: .center)
                // Après la mise en place du panneau, sinon le focus n'est pas appliqué.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focused = currentID }
            }
        }
    }
}

struct ProgrammeRow: View {
    let programme: Programme
    let availability: CatchupAvailability
    let now: Date

    var body: some View {
        let isOver = programme.hasEnded(at: now) && availability.window == nil
        HStack(spacing: 24) {
            Text(programme.start.clockText).font(Theme.Typeface.meta).secondaryText()
                .frame(width: 88, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) {
                Group {
                    if isOver { Text(programme.title).secondaryText() } else { Text(programme.title).primaryText() }
                }
                .listFont().lineLimit(1)
                if programme.isAiring(at: now) {
                    ProgressLine(progress: programme.progress(at: now), height: 8).frame(width: 300)
                }
            }
            Spacer(minLength: 0)
            if let badge { Text(badge).font(Theme.Typeface.small).fixedSize().secondaryText() }
        }
    }

    private var badge: String? {
        switch availability {
        case .startOver: return "Depuis le début"
        case .available: return "Replay"
        default: return programme.isAiring(at: now) ? "En cours" : nil
        }
    }
}

// MARK: - Transport (replay)

private struct TransportPanel: View {
    let controller: PlaybackController
    @FocusState private var focus: Int?

    var body: some View {
        PlayerPanel {
            if let archive = controller.archive {
                let length = archive.original.programmeEnd.timeIntervalSince(archive.original.programmeStart)
                HStack {
                    DottedLine(parts: [archive.original.isStartOver ? "Depuis le début" : "Replay",
                                       controller.isPaused ? "En pause" : nil].compactMap { $0 })
                    Spacer()
                    Text(Date().clockText).font(Theme.Typeface.button.monospacedDigit()).foregroundStyle(Theme.Palette.textPrimary)
                }
                .frame(height: 44)
                PlayerTitle(text: archive.original.title, width: 1760)
                HStack(spacing: 32) {
                    Text(Self.format(controller.archivePosition))
                    ProgressLine(progress: length > 0 ? controller.archivePosition / length : 0, knob: 30)
                    Text(Self.format(length))
                }
                .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                .frame(height: 36).padding(.top, 16)
                HStack(spacing: 16) {
                    step(0, "Début") { controller.restartArchiveFromBeginning() }
                    step(1, "− 5 min") { controller.seekArchive(by: -300) }
                    step(2, "− 30 s") { controller.seekArchive(by: -30) }
                    Button { controller.togglePlayPause() } label: {
                        Label(controller.isPaused ? "Lecture" : "Pause", systemImage: controller.isPaused ? "play.fill" : "pause.fill")
                    }
                    .focused($focus, equals: 3)
                    step(4, "+ 30 s") { controller.seekArchive(by: 30) }
                    step(5, "+ 5 min") { controller.seekArchive(by: 300) }
                    step(9, "Revenir au direct") { controller.returnToLive() }
                }
                .buttonStyle(ActionButtonStyle(horizontalPadding: 28))
                .padding(.top, 32)
                if archive.format == .mpegts {
                    Text("Archive à lecture séquentielle : les sauts se font par nouvelle requête (précision : 1 min).")
                        .font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary).padding(.top, 16)
                }
            }
        }
        .defaultFocus($focus, 3)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focus = 3 } }
        .onExitCommand { controller.panel = .none }
    }

    private func step(_ id: Int, _ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action).focused($focus, equals: id)
    }

    static func format(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        return total >= 3600 ? String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
                             : String(format: "%02d:%02d", total / 60, total % 60)
    }
}

// MARK: - Pistes audio et informations

/// Titre de section dans un panneau latéral.
struct PanelSection: View {
    let title: String

    var body: some View {
        Text(title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
            .frame(height: 56).padding(.leading, 28).padding(.bottom, 8)
    }
}

/// Piste d'un panneau latéral ; la piste active porte une coche.
struct TrackRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                ChoiceLabel(title: title, isCurrent: isSelected).lineLimit(1)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark").font(.system(size: 28, weight: .bold)).primaryText()
                        .accessibilityLabel("Sélectionné")
                }
            }
        }
        .buttonStyle(RowButtonStyle(height: 80, separator: true))
    }
}

private struct TracksPanel: View {
    let controller: PlaybackController

    var body: some View {
        SidePanel(edge: .trailing, width: 900) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    PanelSection(title: "Audio")
                    let tracks = controller.audioTracks
                    if tracks.isEmpty {
                        Text("Une seule piste disponible.").font(Theme.Typeface.body)
                            .foregroundStyle(Theme.Palette.textSecondary).padding(.leading, 28)
                    }
                    ForEach(tracks) { track in
                        TrackRow(title: track.title, isSelected: track.isSelected) {
                            controller.selectAudioTrack(track.id)
                            controller.panel = .none
                        }
                    }
                    PanelSection(title: "Informations").padding(.top, 40)
                    Text(controller.technicalSummary).font(Theme.Typeface.meta)
                        .foregroundStyle(Theme.Palette.textSecondary).padding(.horizontal, 28)
                    ConnectionSection(controller: controller).padding(.top, 40)
                }
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
        }
        .onExitCommand { controller.panel = .none }
    }
}

/// Diagnostic « réseau ou fournisseur ? » : trois vérifications (réseau local, Internet, serveur
/// du fournisseur) et une conclusion.
private struct ConnectionSection: View {
    let controller: PlaybackController
    @State private var check: PlaybackController.ConnectionCheck?
    @State private var running = false
    @State private var unavailable = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelSection(title: "Connexion")
            Group {
                if let check {
                    row("Réseau local", check.networkDetail, check.report.network)
                    row("Internet", check.internetDetail, check.report.internet)
                    row("Fournisseur", check.providerDetail, check.report.provider)
                    Text(check.report.conclusion).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary).padding(.top, 8)
                } else if unavailable {
                    Text("Diagnostic indisponible sans session.").font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary)
                } else {
                    HStack(spacing: 20) {
                        ProgressView().tint(Theme.Palette.textPrimary)
                        Text("Mesure en cours…").font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary)
                    }
                }
            }
            .padding(.horizontal, 28)
            VStack(alignment: .leading, spacing: 16) {
                Button("Tester à nouveau") { Task { await run() } }
                    .disabled(running)
                if let variant = controller.otherVariants.first {
                    Button("Essayer la version \(PlaybackController.qualityLabel(variant))") {
                        controller.panel = .none
                        controller.switchVariant(to: variant.id)
                    }
                }
            }
            .buttonStyle(ActionButtonStyle(compact: true))
            .padding(.leading, 28).padding(.top, 16)
        }
        .task { await run() }
    }

    private func run() async {
        guard !running else { return }
        running = true
        check = nil
        check = await controller.checkConnection()
        unavailable = check == nil
        running = false
    }

    private func row(_ title: String, _ detail: String, _ status: ConnectionReport.Status) -> some View {
        HStack(spacing: 20) {
            Text(title).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary).fixedSize()
            Spacer()
            Text(detail).font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
            // Un pictogramme et un mot : l'état se lit sans couleur.
            Label(word(status), systemImage: symbol(status)).font(Theme.Typeface.compactButton)
                .foregroundStyle(Theme.Palette.textPrimary).fixedSize()
        }
        .frame(height: 48)
    }

    private func word(_ status: ConnectionReport.Status) -> String {
        switch status {
        case .ok: return "OK"
        case .slow: return "Lent"
        case .failed: return "Échec"
        }
    }

    private func symbol(_ status: ConnectionReport.Status) -> String {
        switch status {
        case .ok: return "checkmark"
        case .slow: return "tortoise.fill"
        case .failed: return "xmark"
        }
    }
}
