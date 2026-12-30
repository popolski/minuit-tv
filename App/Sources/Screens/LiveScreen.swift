import SwiftUI
import UIKit
import MinuitCore

/// Écran « Chaînes », en trois colonnes : catégories, chaînes avec leur programme en cours, puis
/// aperçu et informations de la chaîne sélectionnée. L'**aperçu vidéo en direct** (muet) et le
/// plein écran utilisent le même et unique lecteur : le clic ne recharge pas le flux.
struct LiveScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @FocusState private var categoryFocus: ChannelListContext?
    @State private var focusedChannel: ChannelID?
    @State private var appearance = 0

    var body: some View {
        let context = router.liveContext
        HStack(alignment: .top, spacing: 0) {
            CategoryColumn(focused: $categoryFocus)
                .frame(width: 360)
                .padding(.leading, 64)
                .focusSection()
            VerticalSeparator().padding(.leading, 10).padding(.top, 32).padding(.bottom, 78)
            ChannelListColumn(context: context, categoryFocus: $categoryFocus, focusedChannel: $focusedChannel)
                .frame(width: 568)
                .padding(.leading, 16)
                .focusSection()
            VerticalSeparator().padding(.leading, 18).padding(.top, 32).padding(.bottom, 78)
            Group {
                // Avant tout déplacement : dernière chaîne regardée, sinon la première de la liste.
                if let id = focusedChannel ?? app.preferences.lastChannel ?? app.channels(in: context).first?.id,
                   let channel = app.library.channel(id) {
                    ChannelDetailPanel(channel: channel, context: context)
                        .focusSection()
                } else {
                    Color.clear
                }
            }
            .frame(width: ChannelDetailPanel.width)
            .padding(.leading, 24)
            .padding(.top, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { appearance += 1 }
        .onDisappear { app.playback.stopPreview() }
        // Aperçu : démarre quand le focus reste une seconde sur une chaîne.
        .task(id: PreviewKey(channel: focusedChannel, appearance: appearance)) {
            guard let id = focusedChannel else { return }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled, !router.isPlayerPresented else { return }
            app.playback.startPreview(id)
        }
    }

    private struct PreviewKey: Hashable {
        let channel: ChannelID?
        let appearance: Int
    }
}

// MARK: - Catégories

private struct CategoryColumn: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    var focused: FocusState<ChannelListContext?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Catégories").font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                .frame(height: 56).padding(.leading, 16)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
                    ForEach(entries, id: \.context) { entry in
                        Button { router.liveContext = entry.context } label: {
                            // Nom entier sur deux lignes s'il le faut.
                            ChoiceLabel(title: entry.title, isCurrent: entry.context == router.liveContext)
                                .lineLimit(2).multilineTextAlignment(.leading)
                                .padding(.vertical, 10).frame(minHeight: 64)
                        }
                        .buttonStyle(RowButtonStyle(height: nil, horizontalPadding: 16))
                        .focused(focused, equals: entry.context)
                        .accessibilityIdentifier("sidebar-\(entry.title)")
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(height: 754)
            .padding(.top, 27)
        }
        .padding(.top, 28)
        .defaultFocus(focused, router.liveContext)
        .onExitCommand { backToTopBar() }
        .onChange(of: focused.wrappedValue) { _, value in
            // La liste suit le focus, comme dans les réglages tvOS.
            guard let value, value != router.liveContext else { return }
            router.liveContext = value
            if case .category(let id) = value { app.setLastCategory(id) }
        }
    }

    private var entries: [(context: ChannelListContext, title: String)] {
        [(.all, "Toutes les chaînes"), (.favorites, "Favoris"), (.recents, "Récentes")]
            + app.library.visibleCategories(preferences: app.preferences).map { (.category($0.id), $0.name) }
    }
}

// MARK: - Liste des chaînes

private struct ChannelListColumn: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let context: ChannelListContext
    var categoryFocus: FocusState<ChannelListContext?>.Binding
    @Binding var focusedChannel: ChannelID?
    @FocusState private var focused: ChannelID?

    var body: some View {
        let channels = app.channels(in: context)
        VStack(alignment: .leading, spacing: 0) {
            Text(context.title(in: app)).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1).frame(height: 56).padding(.leading, 21)
            if channels.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(channels) { channel in
                            Button { router.watch(channel.id, context: context, app: app) } label: {
                                ChannelRowContent(channel: channel)
                            }
                            .buttonStyle(RowButtonStyle(separator: true))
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
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                // Sept lignes entières et leurs traits.
                .frame(height: 742)
                .padding(.top, 8)
            }
        }
        .padding(.top, 28)
        .defaultFocus($focused, app.preferences.lastChannel)
        // Retour : de la liste des chaînes vers la catégorie, à gauche (pas de sortie de l'app).
        .onExitCommand { categoryFocus.wrappedValue = context }
        .onChange(of: focused) { _, id in
            if let id { focusedChannel = id }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(context == .favorites ? "Aucun favori pour l'instant" : "Aucune chaîne ici")
                .font(Theme.Typeface.bodyStrong).foregroundStyle(Theme.Palette.textPrimary)
            if context == .favorites {
                Text("Maintenez OK sur une chaîne pour l’ajouter.")
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
            }
        }
        .padding(.leading, 21)
        .padding(.top, 40)
    }
}

extension ChannelListContext {
    @MainActor func title(in app: AppModel) -> String {
        switch self {
        case .all: return "Toutes les chaînes"
        case .favorites: return "Favoris"
        case .recents: return "Récentes"
        case .category(let id): return app.library.categories.first { $0.id == id }?.name ?? "Chaînes"
        }
    }
}

// MARK: - Aperçu et informations

private struct ChannelDetailPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let channel: Channel
    let context: ChannelListContext

    static let width: CGFloat = 776

    var body: some View {
        let variants = app.library.variants(of: channel.id)
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = timeline.date
            let upcoming = app.epg.programmes(channel.id, in: DateInterval(start: now, end: now.addingTimeInterval(8 * 3600)))
            let current = upcoming.first { $0.isAiring(at: now) }
            let next = upcoming.first { $0.start >= now }
            VStack(alignment: .leading, spacing: 0) {
                PreviewBox(channel: channel, programme: current, size: CGSize(width: Self.width, height: 402))
                DottedLine(parts: [app.displayName(channel), "En direct", QualityBadge.parse(channel.name)?.rawValue].compactMap { $0 })
                    .frame(height: 42).padding(.top, 24)
                TitleText(text: current?.title ?? app.displayName(channel), size: 64, lineHeight: 72, width: Self.width,
                          maxLines: current?.summary == nil ? 2 : 1, minSize: 40)
                    .padding(.top, 6)
                if let current {
                    if let category = current.category {
                        Text(category).font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1).frame(height: 36)
                    }
                    HStack(spacing: 24) {
                        Text(current.start.clockText)
                        ProgressLine(progress: current.progress(at: now))
                        Text(current.end.clockText)
                    }
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                    .frame(height: 36).padding(.top, 12)
                    if let summary = current.summary {
                        Text(summary).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
                            .lineLimit(2).padding(.top, 16)
                    }
                } else {
                    Text("Programme non communiqué").font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
                        .frame(height: 36).padding(.top, 8)
                }
                if let next {
                    Text("Ensuite à \(next.start.clockText) · \(next.title)").font(Theme.Typeface.meta)
                        .foregroundStyle(Theme.Palette.textSecondary).lineLimit(1).frame(height: 36).padding(.top, 10)
                }
                Spacer(minLength: 0)
                if !variants.isEmpty {
                    // Une seule ligne par chaîne dans la liste : les autres versions se choisissent ici.
                    HStack(spacing: 16) {
                        ForEach(variants) { variant in
                            Button { router.watch(variant.id, context: context, app: app) } label: {
                                Text(PlaybackController.qualityLabel(variant) + (variant.id == channel.id ? " · par défaut" : ""))
                            }
                            .buttonStyle(ActionButtonStyle(compact: true))
                        }
                    }
                }
            }
            .frame(height: 848, alignment: .top)
        }
        .onAppear { app.epg.ensureFresh([channel.id]) }
        .onChange(of: channel.id) { _, id in app.epg.ensureFresh([id]) }
    }
}

/// Cadre d'aperçu : vidéo en direct (muette) quand l'aperçu concerne cette chaîne, sinon visuel du
/// programme. Partagé avec le guide (format réduit).
struct PreviewBox: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    let programme: Programme?
    let size: CGSize

    var body: some View {
        let controller = app.playback
        let previewing = controller.isPreview && controller.displayedChannel == channel.id
        ZStack {
            ProgrammeVisual(channel: channel, programme: programme, size: size)
                .id("\(channel.id.rawValue)-\(programme?.id ?? "")")
            if previewing {
                PreviewHost(controller: controller)
                    .opacity(controller.phase == .playing ? 1 : 0)
                    .animation(Theme.Motion.standard, value: controller.phase == .playing)
                switch controller.phase {
                case .tuning where size.width > 400, .recovering where size.width > 400:
                    ProgressView().tint(Theme.Palette.textPrimary)
                case .failed where size.width > 400:
                    Text("Aperçu indisponible").font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.horizontal, 20).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.Palette.background))
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                default:
                    EmptyView()
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }
}

/// Insère la vue de rendu unique du lecteur dans l'aperçu.
struct PreviewHost: UIViewRepresentable {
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

    /// Ne reprend jamais la vue ici : pendant un changement d'onglet, deux aperçus de la même chaîne
    /// sont à l'écran et se l'arracheraient sans fin (application bloquée).
    override func layoutSubviews() {
        super.layoutSubviews()
        if let host = controller?.hostView, host.superview === self { fit(host) }
    }

    /// Ne prend la vue de rendu que pendant l'aperçu : en plein écran, le lecteur la garde.
    func adoptHostIfNeeded() {
        guard window != nil, let controller, controller.isPreview else { return }
        let host = controller.hostView
        if host.superview !== self {
            host.removeFromSuperview()
            addSubview(host)
        }
        fit(host)
    }

    private func fit(_ host: UIView) {
        // Cadre un peu moins haut que 16:9 : la vidéo le remplit, rognée de quelques points en haut
        // et en bas, au lieu d'être encadrée de noir.
        let height = max(bounds.height, bounds.width * 9 / 16)
        host.frame = CGRect(x: 0, y: (bounds.height - height) / 2, width: bounds.width, height: height)
    }
}

// MARK: - Ligne de chaîne

/// Contenu d'une ligne de chaîne (liste, recherche, panneau du lecteur) : logo, puis programme en cours.
struct ChannelRowContent: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    var isCurrent = false
    /// Recherche et panneau du lecteur, plus larges : le nom de la chaîne et les horaires en plus.
    var isDetailed = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let current = app.epg.nowNext(channel.id, at: context.date).now
            HStack(spacing: 24) {
                ChannelLogoView(channel: channel, size: CGSize(width: 160, height: 68), alignment: .leading)
                if isDetailed {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(app.displayName(channel)).listFont().primaryText().lineLimit(1)
                        Text(detail(current)).font(Theme.Typeface.meta).secondaryText().lineLimit(1)
                    }
                } else {
                    Text(current?.title ?? app.displayName(channel)).listFont().primaryText()
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Text("En cours").font(Theme.Typeface.small).primaryText().fixedSize()
                }
                if app.isFavorite(channel.id) {
                    Image(systemName: "star.fill").font(.system(size: 24)).primaryText()
                        .accessibilityLabel("Favori")
                }
            }
        }
    }

    /// « 20:50 – 21:45 · Le Sel des îles · FHD » ; sans programme connu : la catégorie.
    private func detail(_ current: Programme?) -> String {
        var parts: [String] = []
        if let current {
            parts = ["\(current.start.clockText) – \(current.end.clockText)", current.title]
        } else if let category = channel.categoryIDs.first.flatMap({ id in app.library.categories.first { $0.id == id } }) {
            parts = [category.name]
        }
        if let quality = QualityBadge.parse(channel.name) { parts.append(quality.rawValue) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Recherche

struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    @State private var query = ""
    @State private var opened: String?

    var body: some View {
        let hideAdult = app.preferences.hideAdultContent
        let movies = query.isEmpty ? [] : app.vod.movies.search(query, limit: 30, hideAdult: hideAdult)
        let series = query.isEmpty ? [] : app.vod.series.search(query, limit: 30, hideAdult: hideAdult)
        let channels = query.isEmpty ? [] : app.library.search(query, preferences: app.preferences, limit: 80)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 40) {
                    if query.isEmpty {
                        Text("Chaîne, numéro, film ou série").font(Theme.Typeface.body)
                            .foregroundStyle(Theme.Palette.textSecondary).padding(.top, 60)
                            .frame(maxWidth: .infinity)
                    } else if movies.isEmpty, series.isEmpty, channels.isEmpty {
                        Text("Aucun résultat").font(Theme.Typeface.body)
                            .foregroundStyle(Theme.Palette.textSecondary).padding(.top, 60)
                            .frame(maxWidth: .infinity)
                    }
                    if !movies.isEmpty {
                        posterRow("Films", movies.map { (id: "m\($0.id)", title: VODText.title($0.name), url: $0.posterURL, open: AppRouter.VODDetail.movie($0)) })
                    }
                    if !series.isEmpty {
                        posterRow("Séries", series.map { (id: "s\($0.id)", title: VODText.title($0.name), url: $0.posterURL, open: AppRouter.VODDetail.series($0)) })
                    }
                    if !channels.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Chaînes").font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                                .frame(height: 56).padding(.bottom, 10)
                            LazyVStack(spacing: 2) {
                                ForEach(channels) { channel in
                                    Button { router.watch(channel.id, context: .all, app: app) } label: {
                                        ChannelRowContent(channel: channel, isDetailed: true)
                                    }
                                    .buttonStyle(RowButtonStyle(separator: true))
                                    .onAppear { app.epg.ensureFresh([channel.id]) }
                                }
                            }
                        }
                        .padding(.horizontal, Theme.Metrics.safeHorizontal)
                    }
                }
                .padding(.vertical, 20)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .onExitCommand { backToTopBar() }
            .searchable(text: $query, prompt: "Rechercher")
            .background { AppBackground() }
        }
        // Les catalogues de films et séries sont chargés (ou relus du cache) pour la recherche.
        .onAppear {
            app.vod.loadMovies()
            app.vod.loadSeries()
        }
    }

    private func posterRow(_ title: String, _ items: [(id: String, title: String, url: URL?, open: AppRouter.VODDetail)]) -> some View {
        ShelfRow(title: title, titleSpacing: 15) {
            ForEach(items, id: \.id) { item in
                FocusReportingButton(wantsFocus: router.vodDetail == nil && opened == item.id) {
                    opened = item.id
                    router.vodDetail = item.open
                } onFocus: {
                    opened = nil
                } label: {
                    PosterCard(title: item.title, posterURL: item.url)
                }
            }
        }
    }
}
