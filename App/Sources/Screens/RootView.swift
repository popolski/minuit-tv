import SwiftUI
import UIKit
import MinuitCore

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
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

    /// Menu natif de tvOS. Films et séries partagent un onglet : Minuit est d'abord une télévision.
    private var mainScreen: some View {
        @Bindable var router = router
        return TabView(selection: $router.selectedTab) {
            Tab(value: AppRouter.Tab.home) { TabPage(tab: .home, isFullScreen: true) { HomeView() } } label: { Text("Accueil") }
            Tab(value: AppRouter.Tab.live) { TabPage(tab: .live) { LiveScreen() } } label: { Text("Chaînes") }
            Tab(value: AppRouter.Tab.guide) { TabPage(tab: .guide) { GuideScreen() } } label: { Text("Guide") }
            Tab(value: AppRouter.Tab.library) { TabPage(tab: .library) { LibraryScreen() } } label: { Text("Films et séries") }
            Tab(value: AppRouter.Tab.search) { TabPage(tab: .search) { SearchScreen() } } label: { Text("Recherche") }
            Tab(value: AppRouter.Tab.settings) { TabPage(tab: .settings) { SettingsView() } } label: { Text("Réglages") }
        }
        .environment(\.backToTopBar, { SystemTabBar.focus() })
        .onChange(of: router.selectedTab) { router.vodDetail = nil }
        // Fiche ouverte : Retour depuis le menu la ferme, au lieu de quitter l'application.
        .onExitCommand(perform: router.vodDetail == nil ? nil : { router.vodDetail = nil })
    }
}

/// Contenu d'un onglet, en plein écran (1920 × 1080) sous le menu de tvOS.
private struct TabPage<Content: View>: View {
    @Environment(AppRouter.self) private var router
    let tab: AppRouter.Tab
    /// L'accueil occupe aussi la place du menu.
    var isFullScreen = false
    @ViewBuilder let content: Content

    var body: some View {
        let detail = router.selectedTab == tab ? router.vodDetail : nil
        // Taille imposée : aucun contenu (texte long, liste) ne peut agrandir la page.
        GeometryReader { screen in
            ZStack {
                // La page reste en mémoire sous une fiche (focus et défilement retrouvés au retour).
                content
                    .opacity(detail == nil ? 1 : 0)
                    .disabled(detail != nil)
                if let detail { VODDetailScreen(detail: detail) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isFullScreen {
                    DegradedNotice().padding(.horizontal, Theme.Metrics.safeHorizontal)
                }
            }
            .padding(.top, isFullScreen ? 0 : Theme.Metrics.headerHeight)
            .frame(width: screen.size.width, height: screen.size.height)
            .clipped()
            .focusSection()
        }
        .overlay(alignment: .topTrailing) { ClockCorner() }
        .ignoresSafeArea()
        .background { AppBackground() }
    }
}

/// Heure, à droite du menu ; dessous, une expiration proche de l'abonnement.
private struct ClockCorner: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            TimelineView(.periodic(from: .now, by: 20)) { context in
                Text(context.date.clockText).font(.system(size: 31, weight: .semibold).monospacedDigit())
            }
            if let expiryNotice {
                Text(expiryNotice).font(.system(size: 24)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .foregroundStyle(.white)
        .padding(.top, 60)
        .padding(.trailing, Theme.Metrics.safeHorizontal)
        .allowsHitTesting(false)
    }

    /// Seule information de compte qui mérite l'écran principal ; le reste est dans Réglages › Compte.
    private var expiryNotice: String? {
        guard let expiry = app.session?.account.expiresAt else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expiry).day ?? 0
        return days <= 14 ? "Expire dans \(max(0, days)) j" : nil
    }
}

/// Barre d'onglets de tvOS : SwiftUI ne permet pas de lui rendre le focus depuis un écran.
@MainActor
private enum SystemTabBar {
    static func focus() {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let bar = find(in: window), let system = UIFocusSystem.focusSystem(for: window) else { return }
        system.requestFocusUpdate(to: bar)
        system.updateFocusIfNeeded()
    }

    private static func find(in view: UIView) -> UITabBar? {
        if let bar = view as? UITabBar { return bar }
        return view.subviews.lazy.compactMap { find(in: $0) }.first
    }
}

/// « Films et séries » : les deux catalogues sous un même onglet.
private struct LibraryScreen: View {
    @State private var kind = VODScreen.Kind.movies

    var body: some View {
        VStack(spacing: 8) {
            Picker("Catalogue", selection: $kind) {
                Text("Films").tag(VODScreen.Kind.movies)
                Text("Séries").tag(VODScreen.Kind.series)
            }
            .pickerStyle(.segmented)
            .frame(width: 520)
            .focusSection()
            // Identités distinctes : la section choisie n'est pas partagée entre les deux catalogues.
            VODScreen(kind: kind).id(kind)
        }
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
