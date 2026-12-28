import SwiftUI
import UIKit
import MinuitCore

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @FocusState private var navFocus: AppRouter.Tab?
    @State private var showCrashReport = CrashReporter.lastReport != nil && !DemoMode.isEnabled

    var body: some View {
        @Bindable var router = router
        GeometryReader { screen in
            Group {
                switch app.phase {
                case .launching:
                    LoadingView(step: nil)
                case .signedOut(let message):
                    LoginView(message: message)
                case .loading(let step):
                    LoadingView(step: step)
                case .ready, .degraded:
                    mainScreen
                        .fullScreenCover(item: $router.vodItem) { item in
                            VODPlayerScreen(app: app, item: item) { router.vodItem = nil }
                                .ignoresSafeArea()
                        }
                }
            }
            // Taille imposée : aucun contenu (texte long, liste) ne peut agrandir la racine.
            .frame(width: screen.size.width, height: screen.size.height)
        }
        // Écran entier (1920 × 1080) : les marges sont posées par chaque écran.
        .ignoresSafeArea()
        .background { AppBackground() }
        .fullScreenCover(isPresented: $showCrashReport) {
            CrashReportSheet(report: CrashReporter.lastReport ?? "") { showCrashReport = false }
        }
        .fullScreenCover(isPresented: $router.isPlayerPresented) {
            PlayerScreen(app: app) { router.isPlayerPresented = false }
                .ignoresSafeArea()
        }
    }

    private var mainScreen: some View {
        VStack(spacing: 0) {
            TopBar(navFocus: $navFocus)
                .focusSection()
                // Fiche ouverte : Retour depuis le menu la ferme, au lieu de quitter l'application.
                .onExitCommand(perform: router.vodDetail == nil ? nil : { router.vodDetail = nil })
                .zIndex(1)
            DegradedNotice()
                .padding(.horizontal, Theme.Metrics.safeHorizontal)
            ZStack {
                Group {
                    switch router.selectedTab {
                    case .home: HomeView()
                    case .live: LiveScreen()
                    case .guide: GuideScreen()
                    // Identités distinctes : la section choisie n'est pas partagée entre les deux onglets.
                    case .movies: VODScreen(kind: .movies).id(VODScreen.Kind.movies)
                    case .series: VODScreen(kind: .series).id(VODScreen.Kind.series)
                    case .search: SearchScreen()
                    case .settings: SettingsView()
                    }
                }
                // Fiche à la place de l'onglet, qui reste en mémoire (focus et défilement retrouvés
                // au retour). Le menu reste affiché.
                .opacity(router.vodDetail == nil ? 1 : 0)
                .disabled(router.vodDetail != nil)
                if let detail = router.vodDetail {
                    VODDetailScreen(detail: detail)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .focusSection()
            .environment(\.backToTopBar, { navFocus = router.selectedTab })
        }
        // Au lancement, le focus est sur le menu.
        .defaultFocus($navFocus, router.selectedTab)
    }
}

/// Bandeau supérieur : emblème, nom, menu et heure.
private struct TopBar: View {
    @Environment(AppModel.self) private var app
    var navFocus: FocusState<AppRouter.Tab?>.Binding

    var body: some View {
        HStack(spacing: 0) {
            Emblem()
            Text("Minuit").font(Theme.Typeface.wordmark).foregroundStyle(Theme.Palette.textPrimary)
                .fixedSize().padding(.leading, 16)
            Spacer(minLength: 20)
            NavBar(navFocus: navFocus)
            TimelineView(.periodic(from: .now, by: 20)) { context in
                Text(context.date.clockText)
                    .font(Theme.Typeface.button.monospacedDigit())
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .fixedSize()
            }
            .padding(.leading, 40)
        }
        .frame(height: 64)
        .padding(.leading, 138)
        .padding(.trailing, Theme.Metrics.safeHorizontal)
        .padding(.top, 56)
        .frame(height: Theme.Metrics.headerHeight, alignment: .top)
        .overlay(alignment: .bottomTrailing) {
            if let notice = expiryNotice {
                Text(notice).font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.trailing, Theme.Metrics.safeHorizontal).offset(y: 8)
            }
        }
    }

    /// Seule information de compte qui mérite l'écran principal ; le reste est dans Réglages › Compte.
    private var expiryNotice: String? {
        guard let expiry = app.session?.account.expiresAt else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expiry).day ?? 0
        return days <= 14 ? "L’abonnement expire dans \(max(0, days)) j" : nil
    }
}

/// Menu : Accueil, Chaînes, Guide, Films, Séries, Recherche, Réglages. Les noms sont toujours visibles.
private struct NavBar: View {
    @Environment(AppRouter.self) private var router
    var navFocus: FocusState<AppRouter.Tab?>.Binding

    private static let items: [(tab: AppRouter.Tab, title: String)] = [
        (.home, "Accueil"), (.live, "Chaînes"), (.guide, "Guide"), (.movies, "Films"),
        (.series, "Séries"), (.search, "Recherche"), (.settings, "Réglages"),
    ]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Self.items, id: \.tab) { item in
                Button {
                    router.vodDetail = nil
                    router.selectedTab = item.tab
                } label: {
                    NavLabel(title: item.title, isCurrent: router.selectedTab == item.tab)
                }
                .buttonStyle(RowButtonStyle(height: 64, horizontalPadding: 20, fillsWidth: false))
                .accessibilityIdentifier("nav-\(String(describing: item.tab))")
                .focused(navFocus, equals: item.tab)
            }
        }
    }
}

private struct NavLabel: View {
    @Environment(\.onAccent) private var onAccent
    let title: String
    let isCurrent: Bool

    var body: some View {
        // La place du texte est celle du plus gras : rien ne bouge quand la sélection passe.
        Text(title).font(Theme.Typeface.font(.extrabold, 32)).hidden()
            .overlay {
                Text(title)
                    .font(Theme.Typeface.font(isCurrent ? .extrabold : (onAccent ? .bold : .semibold), 32))
                    .primaryText()
            }
            .fixedSize()
    }
}

/// Numéro de build (rapport de plantage : quelle version est installée).
let buildLabel: String = {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    return "v\(version) · build \(build)"
}()

/// Rapport de plantage affiché automatiquement au lancement suivant.
private struct CrashReportSheet: View {
    let report: String
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            TitleText(text: "Minuit s'est fermé de façon inattendue", size: 64, lineHeight: 72, width: 1760, maxLines: 1)
            Text("Prenez une photo de cet écran et envoyez-la : elle indique où l'application s'est arrêtée. \(buildLabel)")
                .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
            ScrollView {
                Text(report.prefix(2600))
                    .font(.system(size: 24, design: .monospaced))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .focusable()
            Button("Fermer", action: close).buttonStyle(ActionButtonStyle())
        }
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .padding(.vertical, Theme.Metrics.safeVertical)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .background { AppBackground() }
        .onExitCommand(perform: close)
    }
}

private struct LoadingView: View {
    let step: String?

    var body: some View {
        VStack(spacing: 40) {
            Emblem(height: 220)
            Text("Minuit").font(Theme.Typeface.title(104)).foregroundStyle(Theme.Palette.textPrimary)
            ProgressView().tint(Theme.Palette.textPrimary)
            Text(step ?? " ").font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary)
        }
    }
}

/// Ligne signalant un mode dégradé (serveur injoignable, cache affiché).
struct DegradedNotice: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if case .degraded(let message) = app.phase {
            HStack(spacing: 24) {
                Text("\(message) Données en cache affichées.").font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.86)
                Spacer()
                Button("Réessayer") { Task { await app.refresh(silently: false) } }
                    .buttonStyle(ActionButtonStyle(compact: true))
            }
            .padding(.bottom, 12)
        }
    }
}
