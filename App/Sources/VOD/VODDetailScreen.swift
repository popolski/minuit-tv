import SwiftUI
import MinuitCore

/// Fiche d'un film ou d'une série, à la place de l'onglet ; le menu reste affiché.
/// Retour ferme la fiche ; le lecteur s'ouvre depuis la racine (aucune feuille à refermer).
struct VODDetailScreen: View {
    @Environment(AppRouter.self) private var router
    let detail: AppRouter.VODDetail

    static let textWidth: CGFloat = 620
    static let visualWidth: CGFloat = 1100

    var body: some View {
        Group {
            switch detail {
            case .movie(let movie): MovieDetailView(movie: movie)
            case .series(let series): SeriesDetailView(series: series)
            }
        }
        .padding(.top, 32)
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onExitCommand { router.vodDetail = nil }
    }
}

/// Colonne de gauche : titre, informations, résumé, actions, générique. Le résumé prend la hauteur
/// laissée par le reste et n'est tronqué qu'au bas de l'écran.
private struct DetailColumn<Actions: View>: View {
    let title: String
    let meta: [String]
    let plot: String?
    let people: [(label: String, value: String?)]
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitleText(text: title, width: VODDetailScreen.textWidth, minSize: 48)
            if !meta.isEmpty {
                DottedLine(parts: meta, font: Theme.Typeface.meta).frame(height: 36).padding(.top, 14)
            }
            if let plot {
                Text(plot).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
                    .padding(.top, 24).layoutPriority(-1)
            }
            actions.padding(.top, 32)
            let credits = people.compactMap { person in person.value.map { (person.label, $0) } }
            if !credits.isEmpty {
                Rectangle().fill(Theme.Palette.separator).frame(height: 2).padding(.top, 32).padding(.bottom, 20)
                ForEach(credits, id: \.0) { label, value in
                    HStack(alignment: .firstTextBaseline, spacing: 24) {
                        Text(label).foregroundStyle(Theme.Palette.textSecondary).fixedSize()
                        Text(value).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                    }
                    .font(Theme.Typeface.meta).frame(height: 44)
                }
            }
        }
        .padding(.top, 20)
        .frame(width: VODDetailScreen.textWidth, height: 848, alignment: .topLeading)
    }
}

// MARK: - Film

private struct MovieDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let movie: Movie
    @State private var details: MovieDetails?
    @State private var loading = true
    @FocusState private var playFocused: Bool

    var body: some View {
        let key = WatchProgress.key(movie: movie.id)
        let resume = app.vod.progress.resumePosition(key)
        let entry = app.vod.progress.entry(key)
        HStack(alignment: .top, spacing: 40) {
            DetailColumn(title: VODText.title(movie.name),
                         meta: VODFormat.meta(year: details?.year ?? movie.year, genre: details?.genre,
                                              duration: details?.durationSeconds, rating: details?.rating ?? movie.rating),
                         plot: details?.plot ?? (loading ? nil : "Pas de résumé fourni."),
                         people: [("Réalisation", details?.director), ("Avec", details?.cast)]) {
                VStack(alignment: .leading, spacing: 16) {
                    if let entry, !entry.finished, resume != nil {
                        HStack(spacing: 24) {
                            ProgressLine(progress: entry.fraction).frame(width: 300)
                            Text(VODFormat.remaining(position: entry.position, duration: entry.duration))
                                .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                        }
                    }
                    Button { play(from: resume ?? 0) } label: {
                        Label(resume.map { "Reprendre à \(VODFormat.clock($0))" } ?? "Regarder", systemImage: "play.fill")
                    }
                    .buttonStyle(ActionButtonStyle(minWidth: 358))
                    .focused($playFocused)
                    .accessibilityIdentifier("vod-play")
                    HStack(spacing: 16) {
                        if resume != nil {
                            Button("Depuis le début") { play(from: 0) }
                        }
                        let finished = entry?.finished ?? false
                        Button(finished ? "Marquer comme non vu" : "Marquer comme vu") {
                            app.vod.setFinished(progressTemplate, !finished)
                        }
                    }
                    .buttonStyle(ActionButtonStyle(compact: true, horizontalPadding: 20))
                }
                .focusSection()
            }
            DetailVisual(urls: [details?.backdropURL, details?.posterURL, movie.posterURL].compactMap { $0 },
                         title: VODText.title(movie.name), size: CGSize(width: VODDetailScreen.visualWidth, height: 833), isLoading: loading)
        }
        .defaultFocus($playFocused, true)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { playFocused = true } }
        .task(id: movie.id) {
            loading = true
            details = await app.vod.movieDetails(movie.id)
            loading = false
        }
    }

    /// Extension confirmée par la fiche si elle diffère de la liste.
    private var playableMovie: Movie {
        var copy = movie
        if let ext = details?.containerExtension { copy.containerExtension = ext }
        return copy
    }

    private var progressTemplate: WatchProgress.Entry {
        VODPlayItem(content: .movie(playableMovie), startPosition: 0)
            .progressEntry(position: 0, duration: Double(details?.durationSeconds ?? 0))
    }

    private func play(from position: Double) {
        router.play(VODPlayItem(content: .movie(playableMovie), startPosition: position), app: app)
    }
}

// MARK: - Série

private struct SeriesDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let series: Series
    @State private var details: SeriesDetails?
    @State private var loading = true
    @State private var season: Int?
    @FocusState private var playFocused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 40) {
            DetailColumn(title: VODText.title(series.name),
                         meta: VODFormat.meta(year: series.year ?? VODText.year(in: details?.releaseDate), genre: details?.genre ?? series.genre,
                                              duration: nil, rating: details?.rating ?? series.rating),
                         plot: details?.plot ?? series.plot ?? (loading ? nil : "Pas de résumé fourni."),
                         people: [("Avec", details?.cast ?? series.cast)]) {
                mainButton.focusSection()
            }
            VStack(alignment: .leading, spacing: 0) {
                DetailVisual(urls: [details?.backdropURL, series.backdropURL, series.posterURL].compactMap { $0 },
                             title: VODText.title(series.name), size: CGSize(width: VODDetailScreen.visualWidth, height: 300),
                             isLoading: loading && series.backdropURL == nil)
                episodesPanel
            }
            .frame(width: VODDetailScreen.visualWidth, height: 908, alignment: .top)
        }
        .defaultFocus($playFocused, true)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { playFocused = true } }
        .task(id: series.id) { await load() }
    }

    /// Toujours présent, pour garder le focus pendant le chargement et le rendre au retour du lecteur.
    private var mainButton: some View {
        let target = details.flatMap { resumeTarget($0) }
        return Button {
            if let details, let target {
                play(target.episode, details: details)
            } else if !loading, details == nil {
                Task { await load() }
            }
        } label: {
            if let target {
                Label(target.label, systemImage: "play.fill")
            } else {
                Text(loading ? "Chargement…" : (details == nil ? "Réessayer" : "Aucun épisode"))
            }
        }
        .buttonStyle(ActionButtonStyle(minWidth: 358))
        .focused($playFocused)
        .accessibilityIdentifier("vod-play")
    }

    private func load() async {
        loading = true
        details = await app.vod.seriesDetails(series.id)
        loading = false
        if season == nil, let details {
            let latest = app.vod.progress.latestEpisode(series: series.id)
            season = details.episodes.first { $0.id == latest?.episodeID }?.season ?? details.seasons.first?.number
        }
    }

    @ViewBuilder private var episodesPanel: some View {
        if let details {
            let current = season ?? details.seasons.first?.number ?? 1
            if details.seasons.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(details.seasons) { item in
                            Button { season = item.number } label: {
                                ChoiceLabel(title: item.name, isCurrent: item.number == current).fixedSize()
                            }
                            .buttonStyle(RowButtonStyle(height: 64, horizontalPadding: 20, fillsWidth: false))
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .padding(.top, 20)
                .focusSection()
            }
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(details.episodes(inSeason: current)) { episode in
                        episodeRow(episode, details: details)
                    }
                }
                .padding(.bottom, Theme.Metrics.safeVertical)
            }
            .scrollIndicators(.hidden)
            .padding(.top, 16)
            .focusSection()
        } else {
            StatusMessage(title: loading ? "Chargement des épisodes…" : "Épisodes indisponibles", isLoading: loading)
                .frame(maxWidth: .infinity).padding(.top, 120)
        }
    }

    private func episodeRow(_ episode: Episode, details: SeriesDetails) -> some View {
        let entry = app.vod.progress.entry(WatchProgress.key(episode: episode.id))
        return Button { play(episode, details: details) } label: {
            HStack(spacing: 24) {
                Text("\(episode.number)").font(Theme.Typeface.bodyStrong.monospacedDigit()).primaryText().frame(width: 52, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    Text(episode.title).listFont().lineLimit(1).primaryText()
                    if let plot = episode.plot {
                        Text(plot).font(Theme.Typeface.small).lineLimit(2).multilineTextAlignment(.leading).secondaryText()
                    }
                    if let entry, !entry.finished, entry.position > 0 {
                        ProgressLine(progress: entry.fraction, height: 8).frame(width: 300)
                    }
                }
                Spacer(minLength: 0)
                if let label = VODText.durationLabel(episode.durationSeconds) {
                    Text(label).font(Theme.Typeface.meta).fixedSize().secondaryText()
                }
                if entry?.finished == true {
                    Image(systemName: "checkmark").font(.system(size: 28, weight: .bold)).primaryText()
                        .accessibilityLabel("Vu")
                }
            }
            .padding(.vertical, 12)
            .frame(minHeight: Theme.Metrics.rowHeight)
        }
        .buttonStyle(RowButtonStyle(height: nil, separator: true))
        .accessibilityIdentifier("episode-\(episode.id)")
        .contextMenu {
            let template = VODPlayItem(content: .episode(series, episode, details), startPosition: 0)
                .progressEntry(position: 0, duration: Double(episode.durationSeconds ?? 0))
            if entry?.finished == true {
                Button("Marquer comme non vu") { app.vod.setFinished(template, false) }
            } else {
                Button("Marquer comme vu") { app.vod.setFinished(template, true) }
            }
        }
    }

    /// Bouton principal : reprise de l'épisode entamé, épisode suivant du dernier vu, ou premier épisode.
    private func resumeTarget(_ details: SeriesDetails) -> (episode: Episode, label: String)? {
        let progress = app.vod.progress
        if let latest = progress.latestEpisode(series: series.id),
           let episode = details.episodes.first(where: { $0.id == latest.episodeID }) {
            if latest.finished, let next = details.episode(after: episode) {
                return (next, "Regarder \(next.code)")
            }
            if !latest.finished {
                let resume = progress.resumePosition(latest.key)
                return (episode, resume.map { "Reprendre \(episode.code) à \(VODFormat.clock($0))" } ?? "Regarder \(episode.code)")
            }
        }
        return details.episodes.first.map { (episode: $0, label: "Regarder \($0.code)") }
    }

    private func play(_ episode: Episode, details: SeriesDetails) {
        let key = WatchProgress.key(episode: episode.id)
        router.play(VODPlayItem(content: .episode(series, episode, details), startPosition: app.vod.progress.resumePosition(key) ?? 0), app: app)
    }
}
