import SwiftUI
import UIKit
import MinuitCore

/// Carte focalisée de l'accueil. Lue seulement par la présentation du haut : les rangées ne
/// sont pas redessinées à chaque déplacement.
@MainActor
@Observable
final class HomeFocus {
    enum Item: Equatable {
        case channel(Channel, ChannelListContext)
        case entry(WatchProgress.Entry)
    }

    var item: Item?
}

/// « Accueil » : le programme choisi en grand (titre et bouton à gauche, visuel à droite), puis les
/// rangées : à l'antenne, reprises, thèmes, marques.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.backToTopBar) private var backToTopBar
    @State private var focus = HomeFocus()

    /// Rangée de l'accueil : titre, précision, chaînes, liste de zapping associée.
    private struct Shelf: Identifiable {
        let id: String
        let title: String
        var hint: String?
        let channels: [Channel]
        let context: ChannelListContext
    }

    /// Thèmes reconnus dans les noms de catégories.
    private static let themes: [(title: String, words: [String])] = [
        ("Sport", ["sport", "foot", "soccer", "rugby", "tennis", "f1", "nba", "bein", "dazn", "eurosport"]),
        ("Cinéma", ["cinema", "film", "movie"]),
        ("Info", ["info", "news", "actualite"]),
        ("Jeunesse", ["enfant", "kids", "jeunesse", "cartoon", "junior"]),
        ("Découverte", ["docu", "decouverte", "nature", "science", "histoire"]),
    ]

    static let heroHeight: CGFloat = 514

    var body: some View {
        let shelves = self.shelves
        let continuing = app.vod.progress.continueWatching(limit: 20)
        VStack(alignment: .leading, spacing: 0) {
            HomeHero(focus: focus, fallback: shelves.first.flatMap { shelf in shelf.channels.first.map { ($0, shelf.context) } })
                .frame(height: Self.heroHeight)
                .padding(.horizontal, Theme.Metrics.safeHorizontal)
                .focusSection()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 60) {
                    ForEach(shelves) { shelf in
                        channelShelf(shelf)
                        if shelf.id == "personal", !continuing.isEmpty {
                            ContinueShelf(entries: continuing, focus: focus)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.top, 26, for: .scrollContent)
            .contentMargins(.bottom, Theme.Metrics.safeVertical, for: .scrollContent)
            // Chaque rangée s'arrête à la même place, son titre toujours visible.
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
        .onExitCommand { backToTopBar() }
    }

    private func channelShelf(_ shelf: Shelf) -> some View {
        ShelfRow(title: shelf.title, hint: shelf.hint) {
            ForEach(shelf.channels) { channel in
                FocusReportingButton {
                    router.watch(channel.id, context: shelf.context, app: app)
                } onFocus: {
                    focus.item = .channel(channel, shelf.context)
                } label: {
                    OnAirCard(channel: channel)
                }
                .accessibilityIdentifier("onair-\(channel.id.rawValue)")
                .contextMenu {
                    Button(app.isFavorite(channel.id) ? "Retirer des favoris" : "Ajouter aux favoris") {
                        app.toggleFavorite(channel.id)
                    }
                }
                .onAppear { app.epg.ensureFresh([channel.id]) }
            }
        }
    }

    /// Vos chaînes, puis une rangée par thème présent dans le catalogue, puis les marques
    /// les plus fournies. Une rangée de moins de 3 chaînes n'est pas montrée.
    private var shelves: [Shelf] {
        let (personal, personalContext) = selection
        let hint: String? = app.preferences.favorites.isEmpty ? "Maintenez OK sur une chaîne pour l’ajouter à vos favoris" : nil
        var shelves = [Shelf(id: "personal", title: "À l’antenne", hint: hint, channels: personal, context: personalContext)]
        let categories = app.library.visibleCategories(preferences: app.preferences)
        for theme in Self.themes {
            var seen = Set<ChannelID>()
            var channels: [Channel] = []
            for category in categories where theme.words.contains(where: { SearchNormalizer.normalize(category.name).contains($0) }) {
                for channel in app.channels(in: .category(category.id)) where channels.count < 20 && seen.insert(channel.id).inserted {
                    channels.append(channel)
                }
            }
            if channels.count >= 3 {
                shelves.append(Shelf(id: "theme-\(theme.title)", title: theme.title, channels: channels, context: .all))
            }
        }
        for group in ChannelBrands.groups(app.channels(in: .all)) {
            shelves.append(Shelf(id: "brand-\(group.name)", title: group.name,
                                 channels: Array(group.channels.prefix(20)), context: .all))
        }
        return shelves
    }

    /// Favoris d'abord, puis chaînes récentes, complétés par le reste du catalogue
    /// jusqu'à 9 cartes au minimum (une rangée presque vide paraît inachevée).
    private var selection: ([Channel], ChannelListContext) {
        let favorites = app.channels(in: .favorites)
        let recents = app.channels(in: .recents)
        var result: [Channel] = []
        var seen = Set<ChannelID>()
        for channel in favorites + recents where seen.insert(channel.id).inserted { result.append(channel) }
        if result.count < 9 {
            for channel in app.channels(in: .all) where result.count < 9 && seen.insert(channel.id).inserted {
                result.append(channel)
            }
        }
        return (Array(result.prefix(30)), favorites.isEmpty ? .all : .favorites)
    }
}

// MARK: - Présentation du haut

private struct HomeHero: View {
    let focus: HomeFocus
    let fallback: (Channel, ChannelListContext)?

    var body: some View {
        switch focus.item ?? fallback.map({ HomeFocus.Item.channel($0.0, $0.1) }) {
        case .channel(let channel, let context): ChannelHero(channel: channel, context: context)
        case .entry(let entry): EntryHero(entry: entry)
        case nil: Color.clear
        }
    }
}

/// Texte et bouton à gauche, visuel à droite. Le bouton garde sa place quel que soit le titre.
private struct HeroLayout<Visual: View>: View {
    let line: [String]
    let title: String
    let meta: [String]
    let button: String
    let action: () -> Void
    @ViewBuilder let visual: Visual

    static var textWidth: CGFloat { 476 }
    static var visualSize: CGSize { CGSize(width: 1260, height: HomeView.heroHeight) }

    var body: some View {
        HStack(spacing: 24) {
            ZStack(alignment: .topLeading) {
                Color.clear
                VStack(alignment: .leading, spacing: 0) {
                    DottedLine(parts: line).frame(height: 42)
                    TitleText(text: title, width: Self.textWidth, minSize: 48).padding(.top, 15)
                    HStack(spacing: 32) {
                        ForEach(Array(meta.enumerated()), id: \.offset) { _, part in
                            Text(part).font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                        }
                    }
                    .frame(height: 36).padding(.top, 5)
                }
                .padding(.top, 36)
                Button(action: action) { Label(button, systemImage: "play.fill") }
                    .buttonStyle(ActionButtonStyle(minWidth: 350))
                    .accessibilityIdentifier("home-play")
                    .padding(.top, 391)
            }
            .frame(width: Self.textWidth)
            visual.frame(width: Self.visualSize.width, height: Self.visualSize.height)
        }
    }
}

private struct ChannelHero: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let channel: Channel
    let context: ChannelListContext

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let current = app.epg.nowNext(channel.id, at: timeline.date).now
            HeroLayout(line: [app.displayName(channel), "En direct"],
                       title: current?.title ?? app.displayName(channel),
                       meta: current.map { [$0.category, "\($0.start.clockText) – \($0.end.clockText)"].compactMap { $0 } }
                           ?? ["Programme non communiqué"],
                       button: "Regarder") {
                router.watch(channel.id, context: context, app: app)
            } visual: {
                ProgrammeVisual(channel: channel, programme: current, size: CGSize(width: 1260, height: HomeView.heroHeight))
                    .id("\(channel.id.rawValue)-\(current?.id ?? "")")
            }
        }
        .onAppear { app.epg.ensureFresh([channel.id]) }
    }
}

private struct EntryHero: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let entry: WatchProgress.Entry
    @State private var backdrop: URL?
    @State private var isLoading = true

    var body: some View {
        HeroLayout(line: [entry.queued ? "À suivre" : "Reprendre"], title: entry.title,
                   meta: [entry.subtitle, entry.queued ? nil : VODFormat.remaining(position: entry.position, duration: entry.duration)].compactMap { $0 },
                   button: "Reprendre") {
            router.vodDetail = app.vod.detail(for: entry)
        } visual: {
            DetailVisual(urls: [backdrop, entry.imageURL].compactMap { $0 }, title: entry.title,
                         size: CGSize(width: 1260, height: HomeView.heroHeight), isLoading: isLoading)
        }
        .id(entry.key)
        .task(id: entry.key) {
            // On ne demande la fiche (image large) que si le focus reste sur la carte.
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            switch entry.kind {
            case .movie: backdrop = await app.vod.movieDetails(entry.itemID)?.backdropURL
            case .episode: backdrop = await app.vod.seriesDetails(entry.itemID)?.backdropURL
            }
            isLoading = false
        }
    }
}

// MARK: - Rangées

/// Rangée horizontale avec son titre, dans les marges de l'écran.
struct ShelfRow<Content: View, Accessory: View>: View {
    let title: String
    var hint: String?
    var titleSpacing: CGFloat = 21
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: titleSpacing) {
            HStack(spacing: 32) {
                Text(title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                if let hint {
                    Text(hint).font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                accessory
            }
            .frame(height: 56)
            .padding(.horizontal, Theme.Metrics.safeHorizontal)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: Theme.Metrics.cardSpacing) { content }
                    .padding(.horizontal, Theme.Metrics.safeHorizontal)
            }
            .scrollIndicators(.hidden)
        }
        .focusSection()
    }
}

extension ShelfRow where Accessory == EmptyView {
    init(title: String, hint: String? = nil, titleSpacing: CGFloat = 21, @ViewBuilder content: () -> Content) {
        self.init(title: title, hint: hint, titleSpacing: titleSpacing, content: content, accessory: { EmptyView() })
    }
}

/// Bouton « visuel » qui signale quand il reçoit le focus, sans faire redessiner la rangée.
struct FocusReportingButton<Label: View>: View {
    let action: () -> Void
    let onFocus: () -> Void
    /// Passe à vrai quand ce bouton doit reprendre le focus (retour d'une fiche).
    let wantsFocus: Bool
    let label: Label
    @FocusState private var isFocused: Bool

    init(wantsFocus: Bool = false, action: @escaping () -> Void, onFocus: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.wantsFocus = wantsFocus
        self.action = action
        self.onFocus = onFocus
        self.label = label()
    }

    var body: some View {
        Button(action: action) { label }
            .buttonStyle(ArtworkButtonStyle())
            .focused($isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused { onFocus() }
            }
            .onChange(of: wantsFocus) { _, wanted in
                guard wanted else { return }
                // Une fois la fiche retirée et la rangée de nouveau active.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { isFocused = true }
            }
            .onAppear {
                guard wantsFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { isFocused = true }
            }
    }
}

/// Carte 16:9 du direct : image du programme ou couleur de la chaîne, titre dessous.
private struct OnAirCard: View {
    @Environment(AppModel.self) private var app
    let channel: Channel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let current = app.epg.nowNext(channel.id, at: context.date).now
            let title = current?.title ?? app.displayName(channel)
            VStack(alignment: .leading, spacing: 8) {
                ProgrammeVisual(channel: channel, programme: current, size: Theme.Metrics.card)
                    .selectionFrame(title: title)
                CardCaption(text: title)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(app.displayName(channel))
    }
}

/// « Reprendre la lecture » : films entamés et séries en cours (ouvre la fiche, prête à reprendre).
private struct ContinueShelf: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let entries: [WatchProgress.Entry]
    let focus: HomeFocus
    @State private var opened: String?

    var body: some View {
        ShelfRow(title: "Reprendre la lecture") {
            ForEach(entries) { entry in
                FocusReportingButton(wantsFocus: router.vodDetail == nil && opened == entry.key) {
                    opened = entry.key
                    router.vodDetail = app.vod.detail(for: entry)
                } onFocus: {
                    opened = nil
                    focus.item = .entry(entry)
                } label: {
                    ContinueCard(entry: entry)
                }
                .accessibilityIdentifier("continue-\(entry.key)")
                .contextMenu {
                    Button("Retirer de la liste") { app.vod.removeProgress(entry.key) }
                }
            }
        }
    }
}

extension VODService {
    /// Fiche d'une entrée de progression, même si le catalogue n'est pas (encore) chargé.
    func detail(for entry: WatchProgress.Entry) -> AppRouter.VODDetail {
        switch entry.kind {
        case .movie:
            return .movie(movies.item(entry.itemID)
                ?? Movie(id: entry.itemID, name: entry.title, posterURL: entry.imageURL, containerExtension: entry.containerExtension))
        case .episode:
            return .series(series.item(entry.itemID) ?? Series(id: entry.itemID, name: entry.title, posterURL: entry.imageURL))
        }
    }
}
