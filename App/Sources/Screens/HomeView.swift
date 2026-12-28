import SwiftUI
import UIKit
import MinuitCore

/// Carte focalisée de l'accueil. Lue seulement par l'affiche : les rangées ne sont pas
/// redessinées à chaque déplacement.
@MainActor
@Observable
final class HomeFocus {
    enum Item: Equatable {
        case channel(Channel)
        case entry(WatchProgress.Entry)
    }

    var item: Item?
    var context: ChannelListContext?
}

/// « À l'antenne » : l'image du programme focalisé occupe l'écran, avec son titre en grand ;
/// dessous, les rangées d'images (vos chaînes, reprises, thèmes, marques).
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @State private var focus = HomeFocus()

    /// Rangée de l'accueil : titre, précision, chaînes, liste de zapping associée.
    private struct Shelf: Identifiable {
        let id: String
        let title: String
        var hint: String?
        let channels: [Channel]
        let context: ChannelListContext
    }

    /// Thèmes reconnus dans les noms de catégories (mêmes mots-clés que leurs icônes).
    private static let themes: [(title: String, words: [String])] = [
        ("Sport", ["sport", "foot", "soccer", "rugby", "tennis", "f1", "nba", "bein", "dazn", "eurosport"]),
        ("Cinéma", ["cinema", "film", "movie"]),
        ("Info", ["info", "news", "actualite"]),
        ("Jeunesse", ["enfant", "kids", "jeunesse", "cartoon", "junior"]),
        ("Découverte", ["docu", "decouverte", "nature", "science", "histoire"]),
    ]

    var body: some View {
        let shelves = self.shelves
        let continuing = app.vod.progress.continueWatching(limit: 20)
        VStack(alignment: .leading, spacing: 0) {
            HomeHero(focus: focus, fallback: shelves.first?.channels.first, context: selection.1)
                .padding(.leading, 80)
                .padding(.trailing, 80)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 500, alignment: .top)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    ForEach(shelves) { shelf in
                        VStack(alignment: .leading, spacing: 26) {
                            channelShelf(shelf)
                            if shelf.id == "personal", !continuing.isEmpty {
                                ContinueShelf(entries: continuing, focus: focus)
                            }
                        }
                    }
                }
                .padding(.top, 26)
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.bottom, 60)
        .onDisappear { router.stage.leave(.home) }
    }

    private func channelShelf(_ shelf: Shelf) -> some View {
        ShelfRow(title: shelf.title, hint: shelf.hint) {
            ForEach(shelf.channels) { channel in
                FocusReportingButton {
                    router.watch(channel.id, context: shelf.context, app: app)
                } onFocus: {
                    focus.context = shelf.context
                    focus.item = .channel(channel)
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

// MARK: - Affiche

private struct HomeHero: View {
    let focus: HomeFocus
    let fallback: Channel?
    let context: ChannelListContext
    @Environment(AppRouter.self) private var router
    @Environment(AppModel.self) private var app

    var body: some View {
        switch focus.item ?? fallback.map({ HomeFocus.Item.channel($0) }) {
        case .channel(let channel):
            ChannelHero(channel: channel, context: focus.context ?? context)
        case .entry(let entry):
            HStack(spacing: 40) {
                VStack(alignment: .leading, spacing: 24) {
                    EntryHero(entry: entry)
                    watchButton { router.vodDetail = app.vod.detail(for: entry) }
                }.frame(width: 650)
                if let artwork = router.stage.artwork {
                    HeroArtworkView(artwork: artwork)
                } else {
                    Theme.Palette.surface.overlay {
                        Text(entry.title).font(Theme.Typeface.title()).padding()
                    }
                }
            }
        case nil: Color.clear
        }
    }
}

private func watchButton(_ action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Label("Regarder", systemImage: "play.fill")
            .font(Theme.Typeface.title(36)).primaryText()
            .frame(height: 52)
    }
    .buttonStyle(GlassRowButtonStyle(cornerRadius: 20, horizontalPadding: 36, verticalPadding: 18))
    .fixedSize()
}

private struct ChannelHero: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let channel: Channel
    let context: ChannelListContext

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { tick in
            let current = app.epg.nowNext(channel.id, at: tick.date).now
            HStack(spacing: 40) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 18) {
                        Text(app.displayName(channel)).font(Theme.Typeface.title(32)).lineLimit(1)
                        LiveMark(size: 30)
                    }
                    HeroTitle(text: current?.title ?? app.displayName(channel), size: 96)
                        .frame(maxHeight: 224, alignment: .leading)
                    if let current {
                        HStack(spacing: 16) {
                            if let category = current.category {
                                Text(category).lineLimit(1)
                            }
                            Text("\(current.start.clockText) – \(current.end.clockText)").fixedSize()
                        }
                        .font(Theme.Typeface.time(28))
                    } else {
                        Text("Programme non communiqué").font(Theme.Typeface.body(26))
                    }
                    watchButton { router.watch(channel.id, context: context, app: app) }
                        .padding(.top, 12)
                }
                .foregroundStyle(Theme.Palette.textPrimary)
                .frame(width: 490, alignment: .leading)
                ArtworkView(channel: channel, programme: current, resolution: 1920)
                    .id(channel.id)
            }
        }
        .onAppear { app.epg.ensureFresh([channel.id]) }
    }
}

private struct EntryHero: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let entry: WatchProgress.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.queued ? "À suivre" : "Reprendre").font(Theme.Typeface.label(27)).foregroundStyle(Theme.Palette.moon)
            HeroTitle(text: entry.title).padding(.top, 24)
            if let subtitle = entry.subtitle {
                Text(subtitle).font(Theme.Typeface.label(27)).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1).padding(.top, 20)
            }
            if !entry.queued {
                HStack(spacing: 20) {
                    ProgressLine(progress: entry.fraction, height: 5)
                    Text(VODFormat.remaining(position: entry.position, duration: entry.duration))
                        .font(Theme.Typeface.time(26)).foregroundStyle(Theme.Palette.textSecondary).fixedSize()
                }
                .frame(width: 640)
                .padding(.top, 22)
            }
        }
        .task(id: entry.key) {
            router.ambient = Theme.Palette.moon
            let poster = [entry.imageURL].compactMap { $0 }
            // On ne demande la fiche (image large) que si le focus reste sur la carte.
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let backdrop: URL?
            switch entry.kind {
            case .movie: backdrop = await app.vod.movieDetails(entry.itemID)?.backdropURL
            case .episode: backdrop = await app.vod.seriesDetails(entry.itemID)?.backdropURL
            }
            guard !Task.isCancelled else { return }
            router.stage.show(HeroStage.Scene(urls: [backdrop].compactMap { $0 } + poster), owner: .home)
        }
    }
}

// MARK: - Rangées

/// Rangée horizontale d'images avec son titre ; part du bord gauche de l'écran, sous le menu.
struct ShelfRow<Content: View>: View {
    let title: String
    var hint: String?
    var spacing: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 20) {
                Text(title).font(Theme.Typeface.display(42)).foregroundStyle(Theme.Palette.textPrimary.opacity(0.92))
                if let hint {
                    Text(hint).font(Theme.Typeface.caption(21)).foregroundStyle(Theme.Palette.textTertiary)
                }
            }
            .padding(.leading, Theme.Metrics.contentLeading)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: spacing) { content }
                    .padding(.leading, Theme.Metrics.contentLeading)
                    .padding(.trailing, Theme.Metrics.safeHorizontal)
            }
            .scrollIndicators(.hidden)
            .mask { Rectangle().padding(.horizontal, 80) }
        }
        .focusSection()
    }
}

/// Bouton « image » qui signale quand il reçoit le focus, sans faire redessiner la rangée.
struct FocusReportingButton<Label: View>: View {
    let action: () -> Void
    let onFocus: () -> Void
    let label: Label
    @FocusState private var isFocused: Bool

    init(action: @escaping () -> Void, onFocus: @escaping () -> Void, @ViewBuilder label: () -> Label) {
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
    }
}

/// Carte 16:9 : image du programme, logo, avancement ; titre et temps restant dessous.
private struct OnAirCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardFocused) private var isFocused
    let channel: Channel
    @State private var glow = Theme.Palette.moon

    static let size = CGSize(width: 428, height: 207)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let current = app.epg.nowNext(channel.id, at: now).now
            VStack(alignment: .leading, spacing: 0) {
                ArtworkView(channel: channel, programme: current, cornerLogo: nil) { glow = $0 }
                    .frame(width: Self.size.width, height: Self.size.height)
                    .overlay(alignment: .bottom) {
                        if let current { EdgeProgress(progress: current.progress(at: now)) }
                    }
                    .artworkFocus(glow: glow)
                VStack(alignment: .leading, spacing: 6) {
                    Text(current?.title ?? app.displayName(channel))
                        .font(Theme.Typeface.programme(27)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                    Text(caption(current, now: now))
                        .font(Theme.Typeface.body(21)).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
                }
                .padding(.top, 8)

                .animation(Theme.Motion.focus, value: isFocused)
            }
            .frame(width: Self.size.width, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(app.displayName(channel))
    }

    private func caption(_ programme: Programme?, now: Date) -> String {
        guard let programme else { return "Programme non communiqué" }
        return RemainingTime.label(until: programme.end, from: now) ?? "Terminé"
    }
}

/// Avancement posé sur le bord inférieur d'une image.
struct EdgeProgress: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.22))
                Rectangle().fill(Theme.Palette.ember).frame(width: proxy.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 6)
    }
}

/// « Reprendre » : films entamés et séries en cours (ouvre la fiche, prête à reprendre).
private struct ContinueShelf: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let entries: [WatchProgress.Entry]
    let focus: HomeFocus

    var body: some View {
        ShelfRow(title: "Reprendre la lecture") {
            ForEach(entries) { entry in
                FocusReportingButton {
                    router.vodDetail = app.vod.detail(for: entry)
                } onFocus: {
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
