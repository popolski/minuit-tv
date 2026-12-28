import SwiftUI
import UIKit
import MinuitCore

@main
struct MinuitApp: App {
    @State private var app = AppModel()
    @State private var router = AppRouter()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        CrashReporter.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(router)
                .preferredColorScheme(.dark)
                .task {
                    await app.start()
                    if !app.preferences.favorites.isEmpty || !app.preferences.recents.isEmpty {
                        router.selectedTab = .home
                    }
                    if case .ready = app.phase, let channel = app.resumeChannel {
                        router.watch(channel.id, context: app.preferences.lastCategory.map { .category($0) } ?? .all, app: app)
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                // Veille ou changement d'application : on libère la connexion et le décodeur.
                app.playback.suspend()
                app.activeVOD?.suspend()
                StreamRelay.shared.suspend()
            case .active:
                if router.isPlayerPresented { app.playback.resume() }
                app.activeVOD?.resume()
                if case .ready = app.phase { app.epg.refreshFullIfNeeded() }
            default:
                break
            }
        }
    }
}

/// Navigation globale : présentation du lecteur plein écran.
@MainActor
@Observable
final class AppRouter {
    var isPlayerPresented = false
    var selectedTab: Tab = .live
    /// Couleur d'ambiance du fond (halo), suit la chaîne focalisée.
    var ambient: Color = Theme.Palette.moon
    /// Image d'ambiance (logo ou image du programme focalisé), très floutée en fond.
    var ambientImage: UIImage?
    /// Illustration plein écran (accueil, films, séries).
    let stage = HeroStage()
    /// Section affichée dans l'écran Direct (mémorisée entre les onglets) ; nil : choix initial.
    var liveSection: LiveSection?
    /// Groupe de chaînes affiché dans le guide (mémorisé entre les onglets) ; nil : choix initial.
    var guideContext: ChannelListContext?

    enum LiveSection: Hashable {
        case list(ChannelListContext)
    }

    enum Tab: Hashable { case home, search, live, guide, movies, series, settings }

    /// Fiche de film ou de série affichée par-dessus les onglets.
    enum VODDetail: Equatable {
        case movie(Movie)
        case series(Series)
    }

    var vodDetail: VODDetail?
    /// Film ou épisode en lecture (lecteur plein écran dédié).
    var vodItem: VODPlayItem?

    /// Lance un film ou un épisode. Le direct (aperçu compris) est arrêté d'abord :
    /// beaucoup de comptes n'autorisent qu'une connexion à la fois.
    func play(_ item: VODPlayItem, app: AppModel) {
        app.playback.close()
        vodItem = item
    }

    func watch(_ channel: ChannelID, context: ChannelListContext, app: AppModel) {
        var list = app.channels(in: context).map(\.id)
        if !list.contains(channel) { list = app.channels(in: .all).map(\.id) }
        app.playback.setZapList(list, context: context)
        app.playback.playLive(channel)
        isPlayerPresented = true
    }

    func watchArchive(_ programme: Programme, app: AppModel) {
        app.playback.setZapList(app.channels(in: .all).map(\.id), context: .all)
        isPlayerPresented = true
        Task { await app.playback.playArchive(programme: programme) }
    }
}
