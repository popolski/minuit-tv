import SwiftUI
import MinuitCore

/// Section affichée et titre focalisé d'un onglet Films ou Séries. Le titre focalisé n'est lu
/// que par l'affiche : les rangées ne sont pas redessinées à chaque déplacement.
@MainActor
@Observable
final class VODBrowser {
    enum Section: Hashable {
        case home, all
        case category(CategoryID)
    }

    var section: Section = .home
    var focused: AppRouter.VODDetail?
}

/// Catalogue par rangées ou par catégories.
/// grille complète d'une catégorie choisie dans le menu. Un clic ouvre la fiche.
struct VODScreen: View {
    enum Kind { case movies, series }

    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    let kind: Kind
    @State private var browser = VODBrowser()
    @FocusState private var sidebarFocus: VODBrowser.Section?

    private var vod: VODService { app.vod }
    private var hideAdult: Bool { app.preferences.hideAdultContent }

    var body: some View {
        ZStack(alignment: .leading) {
            RailMenu(entries: entries, selected: browser.section, identifierPrefix: "vod-sidebar-", focused: $sidebarFocus) { section in
                browser.section = section
            }
            .onExitCommand { backToTopBar() }
            .onChange(of: sidebarFocus) { _, value in
                if let value, value != browser.section { browser.section = value }
            }
            .background(Theme.Palette.night)
            .frame(width: sidebarFocus == nil ? 72 : Theme.Metrics.railWidth, alignment: .trailing)
            .clipped()
            .mask { Rectangle().fill(sidebarFocus == nil ? Color.clear : Color.white) }
            .focusSection()
            .zIndex(2)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .onExitCommand { sidebarFocus = browser.section }
                .focusSection()
        }
        .padding(.bottom, 60)
        .onAppear {
            router.ambient = Theme.Palette.moon
            router.ambientImage = nil
            switch kind {
            case .movies: vod.loadMovies()
            case .series: vod.loadSeries()
            }
        }
        .onDisappear { router.stage.leave(kind.stageOwner) }
    }

    private var state: VODService.State { kind == .movies ? vod.movieState : vod.seriesState }

    private var categories: [ChannelCategory] {
        kind == .movies ? vod.movies.visibleCategories(hideAdult: hideAdult) : vod.series.visibleCategories(hideAdult: hideAdult)
    }

    private var entries: [RailEntry<VODBrowser.Section>] {
        var entries: [RailEntry<VODBrowser.Section>] = [
            RailEntry(value: .home, title: "À la une", icon: "house"),
            RailEntry(value: .all, title: kind == .movies ? "Tous les films" : "Toutes les séries", icon: "square.grid.2x2"),
        ]
        for (index, category) in categories.enumerated() {
            entries.append(RailEntry(value: .category(category.id), title: category.name,
                                     icon: CategoryIcon.symbol(for: category.name), startsGroup: index == 0))
        }
        return entries
    }

    // MARK: Contenu

    @ViewBuilder private var content: some View {
        switch state {
        case .idle, .loading:
            VStack(spacing: 22) {
                ProgressView().tint(Theme.Palette.moon)
                Text(kind == .movies ? "Chargement des films…" : "Chargement des séries…")
                    .font(Theme.Typeface.label()).foregroundStyle(Theme.Palette.textSecondary)
                Text("La première fois, un grand catalogue peut prendre une minute.")
                    .font(Theme.Typeface.caption()).foregroundStyle(Theme.Palette.textTertiary)
            }
            .frame(maxWidth: .infinity).padding(.top, 260)
        case .failed(let message):
            VStack(spacing: 22) {
                Image(systemName: "exclamationmark.triangle").font(.system(size: 60, weight: .light)).foregroundStyle(Theme.Palette.ember)
                Text(message).font(Theme.Typeface.title(32)).foregroundStyle(Theme.Palette.textPrimary).multilineTextAlignment(.center)
                Button("Réessayer") { kind == .movies ? vod.loadMovies(force: true) : vod.loadSeries(force: true) }
            }
            .frame(maxWidth: .infinity).padding(.top, 240)
        case .ready:
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    switch browser.section {
                    case .home: VODShelves(kind: kind, categories: categories, browser: browser)
                    case .all: VODGrid(kind: kind, category: nil, title: kind == .movies ? "Tous les films" : "Toutes les séries", browser: browser)
                    case .category(let id):
                        VODGrid(kind: kind, category: id, title: categories.first { $0.id == id }?.name ?? "Catégorie", browser: browser)
                            .id(id)
                    }
                }
            }
        }
    }
}

extension VODScreen.Kind {
    var stageOwner: HeroStage.Owner { self == .movies ? .movies : .series }
    var icon: String { self == .movies ? "film" : "tv" }
}

// MARK: - Cartes

/// Affiche prête à l'affichage (film, série ou reprise).
private struct VODCard: Identifiable {
    let id: String
    let title: String
    let posterURL: URL?
    var progress: Double?
    var finished = false
    let open: AppRouter.VODDetail
}

extension VODService {
    fileprivate func card(_ movie: Movie) -> VODCard {
        let key = WatchProgress.key(movie: movie.id)
        let entry = progress.entry(key)
        let fraction: Double? = entry.flatMap { (e: WatchProgress.Entry) -> Double? in e.finished ? nil : e.fraction }
        return VODCard(id: key, title: VODText.title(movie.name), posterURL: movie.posterURL, progress: fraction,
                       finished: entry?.finished ?? false, open: .movie(movie))
    }

    fileprivate func card(_ series: Series) -> VODCard {
        VODCard(id: "s\(series.id)", title: VODText.title(series.name), posterURL: series.posterURL, open: .series(series))
    }

    fileprivate func recentCards(_ kind: VODScreen.Kind, limit: Int, hideAdult: Bool) -> [VODCard] {
        switch kind {
        case .movies: return movies.recentlyAdded(limit: limit, hideAdult: hideAdult).map { card($0) }
        case .series: return series.recentlyAdded(limit: limit, hideAdult: hideAdult).map { card($0) }
        }
    }

    fileprivate func cards(_ kind: VODScreen.Kind, category: CategoryID?, limit: Int = .max, hideAdult: Bool) -> [VODCard] {
        switch kind {
        case .movies:
            let items = category.map { movies.items(in: $0, hideAdult: hideAdult) } ?? movies.all(hideAdult: hideAdult)
            return items.prefix(limit).map { card($0) }
        case .series:
            let items = category.map { series.items(in: $0, hideAdult: hideAdult) } ?? series.all(hideAdult: hideAdult)
            return items.prefix(limit).map { card($0) }
        }
    }
}

private struct VODPosterButton: View {
    @Environment(AppRouter.self) private var router
    let card: VODCard
    let icon: String
    let browser: VODBrowser

    var body: some View {
        FocusReportingButton {
            router.vodDetail = card.open
        } onFocus: {
            browser.focused = card.open
        } label: {
            PosterCard(title: card.title, posterURL: card.posterURL, progress: card.progress, finished: card.finished, icon: icon)
        }
        .accessibilityIdentifier("vod-\(card.id)")
    }
}

// MARK: - À la une : rangées

private struct VODShelves: View {
    let kind: VODScreen.Kind
    let categories: [ChannelCategory]
    let browser: VODBrowser

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                VODResumeShelf(kind: kind, browser: browser)
                VODShelf(kind: kind, category: nil, title: "Ajouts récents", browser: browser)
                ForEach(categories) { category in
                    VODShelf(kind: kind, category: category.id, title: category.name, browser: browser)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
    }
}

/// Une rangée : ajouts récents (`category` nil) ou premiers titres d'une catégorie.
private struct VODShelf: View {
    @Environment(AppModel.self) private var app
    let kind: VODScreen.Kind
    let category: CategoryID?
    let title: String
    let browser: VODBrowser

    var body: some View {
        let hideAdult = app.preferences.hideAdultContent
        let cards = category == nil ? app.vod.recentCards(kind, limit: 60, hideAdult: hideAdult)
                                    : app.vod.cards(kind, category: category, limit: 60, hideAdult: hideAdult)
        if !cards.isEmpty {
            ShelfRow(title: title, spacing: 16) {
                ForEach(cards) { VODPosterButton(card: $0, icon: kind.icon, browser: browser) }
            }
        }
    }
}

private struct VODResumeShelf: View {
    @Environment(AppModel.self) private var app
    let kind: VODScreen.Kind
    let browser: VODBrowser

    var body: some View {
        let entries = app.vod.progress.continueWatching(limit: 40).filter { ($0.kind == .movie) == (kind == .movies) }
        if !entries.isEmpty {
            ShelfRow(title: "Reprendre la lecture", spacing: 16) {
                ForEach(entries) { entry in
                    VODPosterButton(card: VODCard(id: entry.key, title: entry.title, posterURL: entry.imageURL,
                                                  progress: entry.queued ? nil : entry.fraction, open: app.vod.detail(for: entry)),
                                    icon: kind.icon, browser: browser)
                }
            }
        }
    }
}

// MARK: - Grille d'une catégorie

private struct VODGrid: View {
    @Environment(AppModel.self) private var app
    let kind: VODScreen.Kind
    let category: CategoryID?
    let title: String
    let browser: VODBrowser

    var body: some View {
        let cards = app.vod.cards(kind, category: category, hideAdult: app.preferences.hideAdultContent)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline, spacing: 20) {
                    Text(title).font(Theme.Typeface.label(27)).foregroundStyle(Theme.Palette.textPrimary.opacity(0.92)).lineLimit(1)
                    Text("\(cards.count) titre\(cards.count > 1 ? "s" : "")")
                        .font(Theme.Typeface.caption(21)).foregroundStyle(Theme.Palette.textTertiary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(PosterCard.size.width), spacing: 16), count: 7),
                          alignment: .leading, spacing: 36) {
                    ForEach(cards) { VODPosterButton(card: $0, icon: kind.icon, browser: browser) }
                }
            }
            .padding(.leading, Theme.Metrics.contentLeading)
            .padding(.top, 6)
            .padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
    }
}

extension AppRouter.VODDetail {
    var key: String {
        switch self {
        case .movie(let movie): return "m\(movie.id)"
        case .series(let series): return "s\(series.id)"
        }
    }

    var title: String {
        switch self {
        case .movie(let movie): return VODText.title(movie.name)
        case .series(let series): return VODText.title(series.name)
        }
    }

    /// Ce que la liste donne déjà, avant la fiche.
    var meta: String {
        switch self {
        case .movie(let movie): return VODFormat.meta(year: movie.year, genre: nil, duration: nil, rating: movie.rating)
        case .series(let series): return VODFormat.meta(year: series.year, genre: series.genre, duration: nil, rating: series.rating)
        }
    }

    var plot: String? {
        switch self {
        case .movie: return nil
        case .series(let series): return series.plot
        }
    }

    /// Images connues sans la fiche, de la plus large à l'affiche.
    var images: [URL] {
        switch self {
        case .movie(let movie): return [movie.posterURL].compactMap { $0 }
        case .series(let series): return [series.backdropURL, series.posterURL].compactMap { $0 }
        }
    }
}
