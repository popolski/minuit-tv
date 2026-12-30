import SwiftUI
import UIKit
import MinuitCore

/// Chaîne montrée en fond de l'accueil. Lue seulement par le fond et la présentation : les
/// rangées ne sont pas redessinées à chaque déplacement.
@MainActor
@Observable
final class HomeFocus {
    var channel: Channel?
}

/// « Accueil » : le direct en plein écran. La dernière chaîne regardée joue en fond, sans le son ;
/// s'arrêter sur une autre chaîne la met à l'image. Composants natifs de tvOS (boutons, cartes).
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @State private var focus = HomeFocus()
    /// Vrai quand les rangées du dessous couvrent l'image.
    @State private var isBrowsing = false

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

    static let margin: CGFloat = 80
    /// Haut de l'écran réservé au menu de tvOS.
    static let menuHeight: CGFloat = 140

    var body: some View {
        let shelves = self.shelves
        let fallback = app.preferences.lastChannel.flatMap { app.library.channel($0) } ?? shelves.first?.channels.first
        ZStack {
            if let fallback {
                HomeBackdrop(focus: focus, fallback: fallback, isDimmed: isBrowsing)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 44) {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer(minLength: 0)
                        if let fallback {
                            HomeInfo(focus: focus, fallback: fallback).focusSection()
                        }
                        if let first = shelves.first { row(first).padding(.top, 40) }
                    }
                    .frame(height: 1080 - Self.menuHeight - 50)
                    ForEach(shelves.dropFirst()) { row($0) }
                }
                .scrollTargetLayout()
                .padding(.bottom, 60)
            }
            .contentMargins(.top, Self.menuHeight, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 200 } action: { _, scrolled in
                withAnimation(.easeInOut(duration: 0.3)) { isBrowsing = scrolled }
            }
        }
        // Retour du lecteur : l'accueil montre la chaîne qu'on vient de quitter, même après un zapping.
        .onChange(of: router.isPlayerPresented) { _, presented in
            if presented { focus.channel = nil }
        }
    }

    private func row(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .firstTextBaseline, spacing: 28) {
                Text(shelf.title).font(Theme.Typeface.title(36))
                if let hint = shelf.hint {
                    Text(hint).font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, Self.margin)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 40) {
                    ForEach(shelf.channels) { channel in
                        LiveChannelCard(channel: channel) {
                            router.watch(channel.id, context: shelf.context, app: app)
                        } onFocus: {
                            focus.channel = channel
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
                .padding(.horizontal, Self.margin)
            }
            .scrollIndicators(.hidden)
            // Hauteur fixe : sinon la rangée prend toute la place libre et remonte en haut de l'écran.
            .frame(height: LiveChannelCard.height)
            // La carte sélectionnée se soulève : elle ne doit pas être coupée.
            .scrollClipDisabled()
        }
        .focusSection()
    }

    /// Vos chaînes, puis une rangée par thème présent dans le catalogue, puis les marques
    /// les plus fournies. Une rangée de moins de 3 chaînes n'est pas montrée.
    private var shelves: [Shelf] {
        let (personal, personalContext) = selection
        let hint: String? = app.preferences.favorites.isEmpty ? "Maintenez OK sur une chaîne pour l’ajouter à vos favoris" : nil
        var shelves = [Shelf(id: "personal", title: "Mes chaînes", hint: hint, channels: personal, context: personalContext)]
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

// MARK: - Direct en fond

/// Seul le fond suit la sélection : les rangées ne sont pas redessinées.
private struct HomeBackdrop: View {
    let focus: HomeFocus
    let fallback: Channel
    let isDimmed: Bool

    var body: some View { LiveBackdrop(channel: focus.channel ?? fallback, style: .home, isDimmed: isDimmed) }
}

/// Programme en cours sur la chaîne à l'image, et ses deux actions.
private struct HomeInfo: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    let focus: HomeFocus
    let fallback: Channel

    var body: some View {
        let channel = focus.channel ?? fallback
        VStack(alignment: .leading, spacing: 0) {
            DegradedNotice()
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                LiveHeadline(channel: channel, programme: app.epg.nowNext(channel.id, at: timeline.date).now, width: 1500)
            }
            HStack(spacing: 32) {
                Button { router.watch(channel.id, context: .all, app: app) } label: {
                    // Assez large pour être sous « Accueil » : Bas depuis le menu y mène.
                    Label("Plein écran", systemImage: "play.fill").frame(minWidth: 400)
                }
                    .accessibilityIdentifier("home-play")
                Button("Programmes") {
                    router.watch(channel.id, context: .all, app: app)
                    app.playback.panel = .programmes
                }
                .accessibilityIdentifier("home-programmes")
            }
            .font(Theme.Typeface.font(.semibold, 30))
            .padding(.top, 24)
        }
        .padding(.horizontal, HomeView.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { app.epg.ensureFresh([channel.id]) }
    }
}

/// Carte d'une chaîne : logo et avancement, programme et nom dessous. La carte se soulève et suit
/// le doigt quand elle est sélectionnée (effet de tvOS).
private struct LiveChannelCard: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    let action: () -> Void
    let onFocus: () -> Void
    @FocusState private var isFocused: Bool

    private static let size = CGSize(width: 262, height: 148)
    /// Carte et ses deux lignes de texte.
    static let height: CGFloat = 236

    var body: some View {
        Button(action: action) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let current = app.epg.nowNext(channel.id, at: context.date).now
                VStack(alignment: .leading, spacing: 16) {
                    tile(progress: current.map { context.date.timeIntervalSince($0.start) / max(1, $0.end.timeIntervalSince($0.start)) })
                        .hoverEffect(.highlight)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(current?.title ?? app.displayName(channel)).font(Theme.Typeface.font(.semibold, 26)).foregroundStyle(Theme.Palette.textPrimary)
                        Text(app.displayName(channel)).font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                    }
                    .lineLimit(1)
                    .frame(width: Self.size.width, alignment: .leading)
                    // La carte soulevée descend un peu : le texte lui laisse la place.
                    .offset(y: isFocused ? 14 : 0)
                    .animation(.easeOut(duration: 0.2), value: isFocused)
                }
            }
        }
        .buttonStyle(.borderless)
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(app.displayName(channel))
    }

    private func tile(progress: Double?) -> some View {
        RoundedRectangle(cornerRadius: 18).fill(.white.opacity(isFocused ? 0.32 : 0.15))
            .overlay {
                ChannelLogoView(channel: channel, size: CGSize(width: 180, height: 66), nameFont: Theme.Typeface.title(34))
                    .offset(y: progress == nil ? 0 : -8)
            }
            .overlay(alignment: .bottom) {
                if let progress {
                    ProgressLine(progress: progress, height: 6).frame(width: 222).padding(.bottom, 15)
                }
            }
            .frame(width: Self.size.width, height: Self.size.height)
    }
}

// MARK: - Rangées des autres écrans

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
            // L'affiche sélectionnée se soulève : elle ne doit pas être coupée.
            .scrollClipDisabled()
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
