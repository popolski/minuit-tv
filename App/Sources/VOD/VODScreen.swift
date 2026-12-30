import SwiftUI
import MinuitCore

/// Section affichée d'un onglet Films ou Séries.
@MainActor
@Observable
final class VODBrowser {
    enum Section: Hashable {
        case home, categories, all
        case category(CategoryID)
    }

    private(set) var section: Section = .home
    /// Dernière catégorie ouverte : retrouvée en revenant à la liste.
    private(set) var lastChoice: Section = .all
    /// Vrai juste après un changement de section : la nouvelle page prend le focus, puis l'éteint.
    var awaitsFocus = false

    func open(_ section: Section) {
        self.section = section
        if section != .home, section != .categories { lastChoice = section }
        awaitsFocus = true
    }
}

/// Onglets « Films » et « Séries » : des rangées de sept affiches (reprises, ajouts récents,
/// catégories). Le bouton « Catégories » mène à la liste complète, puis à la grille d'une
/// catégorie. Un clic sur une affiche ouvre la fiche.
struct VODScreen: View {
    enum Kind { case movies, series }

    @Environment(AppModel.self) private var app
    let kind: Kind
    @State private var browser = VODBrowser()

    private var vod: VODService { app.vod }
    private var hideAdult: Bool { app.preferences.hideAdultContent }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .onAppear {
                switch kind {
                case .movies: vod.loadMovies()
                case .series: vod.loadSeries()
                }
            }
    }

    private var state: VODService.State { kind == .movies ? vod.movieState : vod.seriesState }

    private var categories: [ChannelCategory] {
        kind == .movies ? vod.movies.visibleCategories(hideAdult: hideAdult) : vod.series.visibleCategories(hideAdult: hideAdult)
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .idle, .loading:
            StatusMessage(title: kind == .movies ? "Chargement des films…" : "Chargement des séries…",
                          detail: "La première fois, un grand catalogue peut prendre une minute.", isLoading: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            VStack(spacing: 48) {
                StatusMessage(title: kind == .movies ? "Films indisponibles" : "Séries indisponibles", detail: message)
                Button("Réessayer") { kind == .movies ? vod.loadMovies(force: true) : vod.loadSeries(force: true) }
                    .buttonStyle(ActionButtonStyle())
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .ready:
            switch browser.section {
            case .home:
                VODShelves(kind: kind, categories: categories, browser: browser)
            case .categories:
                VODCategoryList(kind: kind, categories: categories, browser: browser)
            case .all:
                VODGrid(kind: kind, category: nil, title: kind.allTitle, browser: browser)
            case .category(let id):
                VODGrid(kind: kind, category: id, title: categories.first { $0.id == id }?.name ?? "Catégorie", browser: browser)
                    .id(id)
            }
        }
    }
}

extension VODScreen.Kind {
    var allTitle: String { self == .movies ? "Tous les films" : "Toutes les séries" }
}

// MARK: - Affiches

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
    /// Première affiche d'une grille qui vient de s'ouvrir : elle prend le focus.
    var takesFocus = false
    var onFocus: () -> Void = {}
    @State private var opened = false

    var body: some View {
        FocusReportingButton(wantsFocus: router.vodDetail == nil && (opened || takesFocus)) {
            opened = true
            router.vodDetail = card.open
        } onFocus: {
            opened = false
            onFocus()
        } label: {
            PosterCard(title: card.title, posterURL: card.posterURL, progress: card.progress, finished: card.finished)
        }
        .accessibilityIdentifier("vod-\(card.id)")
    }
}

// MARK: - Rangées

private struct VODShelves: View {
    @Environment(AppModel.self) private var app
    let kind: VODScreen.Kind
    let categories: [ChannelCategory]
    let browser: VODBrowser
    @FocusState private var categoriesFocused: Bool

    private struct Shelf: Identifiable {
        let id: String
        let title: String
        var category: CategoryID?
        var cards: [VODCard]?
    }

    var body: some View {
        let shelves = self.shelves
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 23) {
                    ForEach(shelves) { shelf in
                        let cards = shelf.cards
                            ?? app.vod.cards(kind, category: shelf.category, limit: 60, hideAdult: app.preferences.hideAdultContent)
                        ShelfRow(title: shelf.title, titleSpacing: 13) {
                            ForEach(cards) { card in
                                if shelf.id == "resume" {
                                    VODPosterButton(card: card).contextMenu {
                                        Button("Retirer de la liste") { app.vod.removeProgress(card.id) }
                                    }
                                } else {
                                    VODPosterButton(card: card)
                                }
                            }
                        } accessory: {
                            if shelf.id == shelves.first?.id { categoriesButton }
                        }
                        .id(shelf.id)
                    }
                }
                .scrollTargetLayout()
            }
            // La rangée suivante dépasse jusqu'au bord de l'écran ; la dernière garde la marge du bas.
            .contentMargins(.top, 11, for: .scrollContent)
            .contentMargins(.bottom, Theme.Metrics.safeVertical, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .clipped()
            // Retour : d'abord le bouton « Catégories », en haut, puis le menu (tvOS).
            .onExitCommand(perform: categoriesFocused || shelves.isEmpty ? nil : {
                guard let first = shelves.first else { return }
                proxy.scrollTo(first.id, anchor: .top)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { categoriesFocused = true }
            })
        }
        .onAppear {
            guard browser.awaitsFocus else { return }
            browser.awaitsFocus = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { categoriesFocused = true }
        }
    }

    private var categoriesButton: some View {
        Button("Catégories") { browser.open(.categories) }
            .buttonStyle(ActionButtonStyle(compact: true))
            .focused($categoriesFocused)
            .accessibilityIdentifier("vod-categories")
            .frame(maxWidth: .infinity, alignment: .trailing)
            .focusSection()
    }

    /// Reprises, ajouts récents, puis une rangée par catégorie. Une rangée vide n'est pas montrée.
    private var shelves: [Shelf] {
        let hideAdult = app.preferences.hideAdultContent
        let resume = app.vod.progress.continueWatching(limit: 40).filter { ($0.kind == .movie) == (kind == .movies) }.map { entry in
            VODCard(id: entry.key, title: entry.title, posterURL: entry.imageURL,
                    progress: entry.queued ? nil : entry.fraction, open: app.vod.detail(for: entry))
        }
        let recent = app.vod.recentCards(kind, limit: 60, hideAdult: hideAdult)
        var shelves: [Shelf] = []
        if !resume.isEmpty { shelves.append(Shelf(id: "resume", title: "Reprendre la lecture", cards: resume)) }
        if !recent.isEmpty { shelves.append(Shelf(id: "recent", title: "Ajouts récents", cards: recent)) }
        for category in categories {
            shelves.append(Shelf(id: "category-\(category.id.rawValue)", title: category.name, category: category.id))
        }
        return shelves
    }
}

// MARK: - Liste des catégories

private struct VODCategoryList: View {
    let kind: VODScreen.Kind
    let categories: [ChannelCategory]
    let browser: VODBrowser
    @FocusState private var focused: VODBrowser.Section?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Catégories").font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary).frame(height: 56)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: 3), spacing: 2) {
                    row(.all, title: kind.allTitle)
                    ForEach(categories) { row(.category($0.id), title: $0.name) }
                }
                // Place pour l'affiche soulevée, au bord de la grille.
                .padding(14)
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -14)
        }
        .padding(.top, 11)
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .focusSection()
        .onExitCommand { browser.open(.home) }
        .onAppear {
            browser.awaitsFocus = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { focused = browser.lastChoice }
        }
    }

    private func row(_ section: VODBrowser.Section, title: String) -> some View {
        Button { browser.open(section) } label: {
            Text(title).listFont().primaryText().lineLimit(2).multilineTextAlignment(.leading)
        }
        .buttonStyle(RowButtonStyle(separator: true))
        .focused($focused, equals: section)
        .accessibilityIdentifier("vod-category-\(title)")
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
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline, spacing: 24) {
                Text(title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                Text("\(cards.count) titre\(cards.count > 1 ? "s" : "")")
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
            }
            .frame(height: 56)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(PosterCard.size.width), spacing: 16), count: 7),
                          alignment: .leading, spacing: 16) {
                    ForEach(cards) { card in
                        VODPosterButton(card: card, takesFocus: browser.awaitsFocus && card.id == cards.first?.id) {
                            browser.awaitsFocus = false
                        }
                    }
                }
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.top, 11)
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .focusSection()
        .onExitCommand { browser.open(.categories) }
    }
}
