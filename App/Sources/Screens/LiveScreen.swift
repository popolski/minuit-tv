import SwiftUI
import UIKit
import MinuitCore

/// Écran « Direct » :
/// - menu à icônes : À l'antenne, Toutes les chaînes, Favoris, Récentes, catégories ;
/// - « À l'antenne » (`HomeView`) : affiche plein écran et rangées d'images ;
/// - listes : programmes en cours au centre, fiche de la chaîne focalisée à droite avec **aperçu vidéo
///   en direct** (muet). Le clic passe en plein écran sans recharger le flux : l'aperçu et
///   le plein écran utilisent le même et unique lecteur.
struct LiveScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @FocusState private var sidebarFocus: AppRouter.LiveSection?
    @State private var focusedChannel: ChannelID?
    @State private var appearance = 0

    private var section: AppRouter.LiveSection { router.liveSection ?? .list(.all) }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            LiveRail(focused: $sidebarFocus)
                .focusSection()
                .zIndex(2)
            switch section {
            case .onAir:
                HomeView()
                    // Retour : des rangées vers le menu (pas de sortie de l'app).
                    .onExitCommand { sidebarFocus = .onAir }
                    .focusSection()
            case .list(let context):
                ChannelListColumn(context: context, sidebarFocus: $sidebarFocus, focusedChannel: $focusedChannel)
                    .frame(width: 850)
                    .focusSection()
                Group {
                    // Avant tout déplacement : dernière chaîne regardée, sinon la première de la liste.
                    if let id = focusedChannel ?? app.preferences.lastChannel ?? app.channels(in: context).first?.id, let channel = app.library.channel(id) {
                        ChannelDetailPanel(channel: channel, context: context)
                            .focusSection()
                    } else {
                        Color.clear
                    }
                }
                .frame(width: 790)
                .padding(.leading, 60)
                .padding(.trailing, Theme.Metrics.safeHorizontal)
            }
        }
        .onAppear {
            if router.liveSection == nil {
                let hasHistory = !app.preferences.favorites.isEmpty || !app.preferences.recents.isEmpty
                router.liveSection = hasHistory ? .onAir : .list(.all)
            }
            appearance += 1
        }
        .onDisappear { app.playback.stopPreview() }
        .onChange(of: router.liveSection) { _, value in
            if value == .onAir { app.playback.stopPreview() }
        }
        // Aperçu : démarre quand le focus reste une seconde sur une chaîne.
        .task(id: PreviewKey(channel: focusedChannel, appearance: appearance)) {
            guard let id = focusedChannel, case .list = section else { return }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled, !router.isPlayerPresented else { return }
            app.playback.startPreview(id)
        }
        // Lumière du fond : couleur du logo, puis image du programme de la chaîne focalisée.
        .task(id: focusedChannel) { await updateAmbient(for: focusedChannel) }
    }

    private struct PreviewKey: Hashable {
        let channel: ChannelID?
        let appearance: Int
    }

    private func updateAmbient(for id: ChannelID?) async {
        guard let id, let channel = app.library.channel(id) else { return }
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard !Task.isCancelled else { return }
        var logo: PreparedLogo?
        if let url = channel.logoURL { logo = await LogoCache.shared.logo(for: url) }
        guard !Task.isCancelled else { return }
        router.ambient = logo?.tile.glow ?? Theme.Palette.moon
        var image: UIImage?
        if let url = app.epg.nowNext(id).now?.imageURL {
            image = await ArtworkCache.shared.image(for: url, maxPixel: ArtworkView.maxPixel)
        }
        guard !Task.isCancelled else { return }
        router.ambientImage = image
    }
}

// MARK: - Menu

private struct LiveRail: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    var focused: FocusState<AppRouter.LiveSection?>.Binding

    var body: some View {
        RailMenu(entries: entries, selected: router.liveSection ?? .list(.all), identifierPrefix: "sidebar-", focused: focused) { section in
            router.liveSection = section
        }
        .onExitCommand { backToTopBar() }
        .onChange(of: focused.wrappedValue) { _, value in
            // La partie droite suit le focus, comme dans les réglages tvOS.
            if let value, value != router.liveSection {
                router.liveSection = value
                if case .list(.category(let id)) = value { app.setLastCategory(id) }
            }
        }
    }

    private var entries: [RailEntry<AppRouter.LiveSection>] {
        var entries: [RailEntry<AppRouter.LiveSection>] = [
            RailEntry(value: .onAir, title: "À l'antenne", icon: "house"),
            RailEntry(value: .list(.all), title: "Toutes les chaînes", icon: "tv"),
            RailEntry(value: .list(.favorites), title: "Favoris", icon: "star"),
            RailEntry(value: .list(.recents), title: "Récentes", icon: "clock.arrow.circlepath"),
        ]
        for (index, category) in app.library.visibleCategories(preferences: app.preferences).enumerated() {
            entries.append(RailEntry(value: .list(.category(category.id)), title: category.name,
                                     icon: CategoryIcon.symbol(for: category.name), startsGroup: index == 0))
        }
        return entries
    }
}

// MARK: - Liste des chaînes

private struct ChannelListColumn: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let context: ChannelListContext
    var sidebarFocus: FocusState<AppRouter.LiveSection?>.Binding
    @Binding var focusedChannel: ChannelID?
    @FocusState private var focused: ChannelID?

    var body: some View {
        let channels = app.channels(in: context)
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(Theme.Typeface.display(52)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                .padding(.leading, Theme.Metrics.contentLeading - Theme.Metrics.railWidth)
                .padding(.trailing, 20)
                .padding(.bottom, 10)

            if channels.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(channels) { channel in
                            Button { router.watch(channel.id, context: context, app: app) } label: {
                                ChannelRowContent(channel: channel, showsTime: false)
                            }
                            .buttonStyle(PlainRowButtonStyle())
                            .focused($focused, equals: channel.id)
                            .accessibilityIdentifier("channel-\(channel.id.rawValue)")
                            .contextMenu {
                                Button(app.isFavorite(channel.id) ? "Retirer des favoris" : "Ajouter aux favoris") {
                                    app.toggleFavorite(channel.id)
                                }
                                if case .favorites = context {
                                    Button("Monter") { app.moveFavorite(channel.id, by: -1) }
                                    Button("Descendre") { app.moveFavorite(channel.id, by: 1) }
                                }
                            }
                            .onAppear { app.epg.ensureFresh([channel.id]) }
                        }
                    }
                    .padding(.top, 16)
                    .padding(.bottom, 90)
                    .padding(.horizontal, 10)
                }
                .scrollIndicators(.hidden)
                .listFade()
            }
        }
        .padding(.top, 46)
        .defaultFocus($focused, app.preferences.lastChannel)
        // Retour : de la liste des chaînes vers la section, à gauche (pas de sortie de l'app).
        .onExitCommand { sidebarFocus.wrappedValue = .list(context) }
        .onChange(of: focused) { _, id in
            if let id { focusedChannel = id }
        }
    }

    private var title: String {
        switch context {
        case .all: return "Toutes les chaînes"
        case .favorites: return "Favoris"
        case .recents: return "Récentes"
        case .category(let id): return app.library.categories.first { $0.id == id }?.name ?? "Chaînes"
        }
    }

    @ViewBuilder private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: context == .favorites ? "star" : "tv")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(Theme.Palette.moon)
            Text(context == .favorites ? "Aucun favori pour l'instant" : "Aucune chaîne ici")
                .font(Theme.Typeface.title(34)).foregroundStyle(Theme.Palette.textPrimary)
            if context == .favorites {
                Text("Maintenez OK sur une chaîne pour l’ajouter.")
                    .font(Theme.Typeface.body(24)).foregroundStyle(Theme.Palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 140)
    }
}

// MARK: - Fiche de la chaîne (avec aperçu)

private struct ChannelDetailPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let channel: Channel
    let context: ChannelListContext

    var body: some View {
        let variants = app.library.variants(of: channel.id)
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let now = context.date
            let upcoming = app.epg.programmes(channel.id, in: DateInterval(start: now, end: now.addingTimeInterval(8 * 3600)))
            let current = upcoming.first { $0.isAiring(at: now) }
            let next = Array(upcoming.filter { $0.start >= now }.prefix(3))
            VStack(alignment: .leading, spacing: 0) {
                PreviewBox(channel: channel, programme: current)
                Text(current?.title ?? app.displayName(channel))
                    .font(Theme.Typeface.hero(62)).foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(2).minimumScaleFactor(0.65)
                    .padding(.top, 34)
                if let current {
                    HStack(spacing: 20) {
                        Text(current.start.clockText).foregroundStyle(Theme.Palette.textPrimary)
                        ProgressLine(progress: current.progress(at: now), height: 5)
                        Text(current.end.clockText).foregroundStyle(Theme.Palette.textSecondary)
                    }
                    .font(Theme.Typeface.time(26))
                    .padding(.top, 22)
                } else {
                    Text("Programme non communiqué").font(Theme.Typeface.body(26)).foregroundStyle(Theme.Palette.textSecondary)
                        .padding(.top, 18)
                }
                if let summary = current?.summary {
                    Text(summary).font(Theme.Typeface.body(25)).foregroundStyle(Theme.Palette.textSecondary)
                        .lineSpacing(5).lineLimit(2)
                        .padding(.top, 20)
                        .layoutPriority(-1)
                }
                if !next.isEmpty {
                    HStack(alignment: .top, spacing: 36) {
                        ForEach(next) { programme in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(programme.start.clockText).font(Theme.Typeface.time(24)).foregroundStyle(Theme.Palette.textTertiary)
                                Text(programme.title).font(Theme.Typeface.label(23)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.top, 28)
                }
                if !variants.isEmpty {
                    // Une seule ligne par chaîne dans la liste : les autres versions se choisissent ici.
                    HStack(spacing: 12) {
                        ForEach(variants) { variant in
                            // `self.context` : `context` désigne ici celui du TimelineView.
                            Button { router.watch(variant.id, context: self.context, app: app) } label: {
                                Text(PlaybackController.qualityLabel(variant) + (variant.id == channel.id ? " · par défaut" : ""))
                                    .font(Theme.Typeface.label(21)).primaryText()
                            }
                            .buttonStyle(GlassRowButtonStyle(cornerRadius: 24, horizontalPadding: 20, verticalPadding: 9))
                            .fixedSize()
                        }
                    }
                    .padding(.top, 26)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 52)
            .padding(.bottom, 30)
        }
        .onAppear { app.epg.ensureFresh([channel.id]) }
    }
}

/// Cadre d'aperçu 16:9 : vidéo en direct (muette) quand l'aperçu concerne cette chaîne,
/// sinon image du programme ou tuile du logo. Partagé avec la fiche du guide (format réduit).
struct PreviewBox: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    let programme: Programme?
    var size = CGSize(width: 790, height: 444)
    var cornerRadius: CGFloat = 28

    var body: some View {
        let controller = app.playback
        let previewing = controller.isPreview && controller.displayedChannel == channel.id
        ZStack {
            ArtworkView(channel: channel, programme: programme)
            if previewing {
                PreviewHost(controller: controller)
                    .opacity(controller.phase == .playing ? 1 : 0)
                    .animation(Theme.Motion.standard, value: controller.phase == .playing)
                switch controller.phase {
                case .tuning, .recovering:
                    ProgressView().tint(Theme.Palette.textPrimary)
                case .failed:
                    Label("Aperçu indisponible", systemImage: "eye.slash")
                        .font(Theme.Typeface.caption(20)).foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.5)))
                default:
                    EmptyView()
                }
            }
            if previewing && controller.phase == .playing {
                Image(systemName: "speaker.slash.fill").font(.system(size: 18))
                    .foregroundStyle(.white).padding(9).background(Circle().fill(Color.black.opacity(0.4)))
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        // Ombre portée par une forme placée dessous, pas par la vidéo elle-même.
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(Theme.Palette.night)
                .shadow(color: .black.opacity(0.4), radius: 36, y: 18)
        )
    }
}

/// Image d'un programme (guide XMLTV) ou, à défaut, logo de la chaîne sur sa couleur.
struct ArtworkView: View {
    let channel: Channel
    let programme: Programme?
    /// Taille de la pastille du logo posée sur l'image (aucune pastille si `nil`).
    var cornerLogo: CGSize?
    /// Couleur de la chaîne, dès que son logo est connu (halo de focus).
    var onGlow: ((Color) -> Void)?

    @State private var artwork: UIImage?
    @State private var tile: LogoTile.Style?

    static let maxPixel: CGFloat = 900

    init(channel: Channel, programme: Programme?, cornerLogo: CGSize? = nil, onGlow: ((Color) -> Void)? = nil) {
        self.channel = channel
        self.programme = programme
        self.cornerLogo = cornerLogo
        self.onGlow = onGlow
        // Image déjà en mémoire : affichée tout de suite, sans passer par le logo.
        _artwork = State(initialValue: programme?.imageURL.flatMap { ArtworkCache.shared.cached($0, maxPixel: Self.maxPixel) })
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                tile?.background ?? Theme.Palette.surfaceFocused
                LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.42)], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let artwork {
                    Image(uiImage: artwork).resizable().scaledToFill()
                        .frame(width: size.width, height: size.height)
                        .clipped()
                    if let cornerLogo {
                        LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
                        ChannelLogoView(channel: channel, size: cornerLogo) { loaded($0) }
                            .padding(14)
                            .padding(.bottom, 4)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    }
                } else if channel.logoURL == nil {
                    Text(ChannelNameCleaner.clean(channel.name))
                        .font(Theme.Typeface.programme(size.height * 0.17))
                        .foregroundStyle(Theme.Palette.textPrimary.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(24)
                } else {
                    ChannelLogoView(channel: channel, size: CGSize(width: size.width * 0.58, height: size.height * 0.58), showsTile: false) { loaded($0) }
                }
            }
            .frame(width: size.width, height: size.height)
        }
        // L'illustration garde ses couleurs, même dans une ligne focalisée (fond clair).
        .environment(\.onFocusPill, false)
        .task(id: programme?.imageURL) {
            guard let url = programme?.imageURL else { artwork = nil; return }
            artwork = await ArtworkCache.shared.image(for: url, maxPixel: Self.maxPixel)
        }
    }

    private func loaded(_ logo: PreparedLogo) {
        tile = logo.tile
        onGlow?(logo.tile.glow)
    }
}

/// Insère la vue de rendu unique du lecteur dans l'aperçu.
private struct PreviewHost: UIViewRepresentable {
    let controller: PlaybackController

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.controller = controller
        view.backgroundColor = .black
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ view: PreviewContainerView, context: Context) {
        view.controller = controller
        view.adoptHostIfNeeded()
    }
}

final class PreviewContainerView: UIView {
    weak var controller: PlaybackController?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        adoptHostIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        adoptHostIfNeeded()
    }

    /// Ne prend la vue de rendu que pendant l'aperçu : en plein écran, le lecteur la garde.
    func adoptHostIfNeeded() {
        guard window != nil, let controller, controller.isPreview else { return }
        let host = controller.hostView
        if host.superview !== self {
            host.removeFromSuperview()
            addSubview(host)
        }
        host.frame = bounds
    }
}

// MARK: - Ligne de chaîne

/// Contenu d'une ligne de chaîne (liste Direct, recherche, mini-guide du lecteur) : le
/// programme d'abord, la chaîne et sa qualité dessous.
struct ChannelRowContent: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    var isCurrent = false
    var logoSize = CGSize(width: 122, height: 68)
    var showsTime = true
    /// Recherche : c'est la chaîne que l'on cherche, son nom passe en premier.
    var channelFirst = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            row(current: app.epg.nowNext(channel.id, at: context.date).now, now: context.date)
        }
    }

    private func row(current: Programme?, now: Date) -> some View {
        HStack(spacing: 26) {
            ChannelLogoView(channel: channel, size: logoSize)
            VStack(alignment: .leading, spacing: 5) {
                Text(channelFirst ? app.displayName(channel) : (current?.title ?? app.displayName(channel)))
                    .font(Theme.Typeface.programme(30)).lineLimit(1).primaryText()
                HStack(spacing: 10) {
                    if isCurrent { Circle().fill(Theme.Palette.ember).frame(width: 10, height: 10) }
                    Text(caption(current: current)).font(Theme.Typeface.body(22)).lineLimit(1).secondaryText()
                    if app.isFavorite(channel.id) {
                        Image(systemName: "star.fill").font(.system(size: 16)).foregroundStyle(Theme.Palette.moon)
                    }
                }
            }
            Spacer(minLength: 0)
            if let current {
                VStack(alignment: .trailing, spacing: 10) {
                    if showsTime {
                        Text("\(current.start.clockText) – \(current.end.clockText)").font(Theme.Typeface.time(20)).tertiaryText()
                    }
                    ProgressLine(progress: current.progress(at: now), height: 5).frame(width: 120)
                }
                .padding(.trailing, 14)
            }
        }
    }

    /// « Canal Lune · FHD » ; sans programme connu, le nom est déjà au-dessus : catégorie.
    private func caption(current: Programme?) -> String {
        var parts: [String] = []
        if channelFirst {
            if let current { parts.append(current.title) }
        } else if current != nil {
            parts.append(app.displayName(channel))
        }
        if parts.isEmpty, let category = channel.categoryIDs.first.flatMap({ id in app.library.categories.first { $0.id == id } }) {
            parts.append(category.name)
        }
        if let quality = QualityBadge.parse(channel.name) { parts.append(quality.rawValue) }
        return parts.joined(separator: " · ")
    }
}

/// Icône évocatrice selon le nom de la catégorie (repli : dossier).
enum CategoryIcon {
    static func symbol(for name: String) -> String {
        let key = SearchNormalizer.normalize(name)
        let table: [(words: [String], symbol: String)] = [
            (["sport", "foot", "soccer", "rugby", "tennis", "f1", "nba", "nfl", "bein", "dazn", "eurosport"], "sportscourt"),
            (["info", "news", "actualite"], "newspaper"),
            (["cinema", "film", "movie", "ciné"], "film"),
            (["serie", "series"], "tv"),
            (["music", "musique", "radio"], "music.note"),
            (["enfant", "kids", "jeunesse", "cartoon", "junior"], "sparkles"),
            (["docu", "decouverte", "nature", "science", "histoire"], "leaf"),
            (["meteo", "weather"], "cloud.sun"),
            (["cuisine", "food", "cooking"], "fork.knife"),
            (["4k", "uhd"], "sparkles.tv"),
            (["adult", "xxx", "18"], "eye.slash"),
            (["religi"], "building.columns"),
            (["generaliste", "general", "tnt"], "antenna.radiowaves.left.and.right"),
        ]
        for entry in table where entry.words.contains(where: { key.contains($0) }) {
            return entry.symbol
        }
        return "folder"
    }
}

// MARK: - Recherche

struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    @State private var query = ""

    var body: some View {
        let hideAdult = app.preferences.hideAdultContent
        let movies = query.isEmpty ? [] : app.vod.movies.search(query, limit: 30, hideAdult: hideAdult)
        let series = query.isEmpty ? [] : app.vod.series.search(query, limit: 30, hideAdult: hideAdult)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if query.isEmpty {
                        Text("Chaîne, numéro, film ou série").font(Theme.Typeface.body(26))
                            .foregroundStyle(Theme.Palette.textTertiary).padding(.top, 60)
                            .frame(maxWidth: .infinity)
                    }
                    if !movies.isEmpty { posterRow("Films", movies.map { (id: "m\($0.id)", title: VODText.title($0.name), url: $0.posterURL, open: AppRouter.VODDetail.movie($0)) }) }
                    if !series.isEmpty { posterRow("Séries", series.map { (id: "s\($0.id)", title: VODText.title($0.name), url: $0.posterURL, open: AppRouter.VODDetail.series($0)) }) }
                    ForEach(app.library.search(query, preferences: app.preferences, limit: 80)) { channel in
                        Button { router.watch(channel.id, context: .all, app: app) } label: {
                            ChannelRowContent(channel: channel, channelFirst: true)
                        }
                        .buttonStyle(PlainRowButtonStyle())
                        .onAppear { app.epg.ensureFresh([channel.id]) }
                    }
                }
                .padding(.horizontal, 160)
                .padding(.vertical, 20)
            }
            .onExitCommand { backToTopBar() }
            .searchable(text: $query, prompt: "Rechercher")
        }
        // Les catalogues de films et séries sont chargés (ou relus du cache) pour la recherche.
        .onAppear {
            app.vod.loadMovies()
            app.vod.loadSeries()
        }
    }

    private func posterRow(_ title: String, _ items: [(id: String, title: String, url: URL?, open: AppRouter.VODDetail)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.Typeface.label(27)).foregroundStyle(Theme.Palette.textPrimary).padding(.leading, 18)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 36) {
                    ForEach(items, id: \.id) { item in
                        Button { router.vodDetail = item.open } label: {
                            PosterCard(title: item.title, posterURL: item.url, showsTitle: true)
                        }
                        .buttonStyle(ArtworkButtonStyle())
                    }
                }
                .padding(18)
            }
            .scrollClipDisabled()
        }
        .padding(.bottom, 16)
        .focusSection()
    }
}
