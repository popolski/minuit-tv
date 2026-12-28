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
        ZStack {
            switch app.phase {
            case .launching:
                ProgressView().tint(Theme.Palette.moon)
            case .signedOut(let message):
                LoginView(message: message)
                    .padding(.horizontal, Theme.Metrics.safeHorizontal)
            case .loading(let step):
                LoadingView(step: step)
            case .ready, .degraded:
                ZStack {
                VStack(spacing: 0) {
                    TopBar(navFocus: $navFocus)
                        .focusSection()
                        .zIndex(1)
                    DegradedNotice()
                        .padding(.horizontal, Theme.Metrics.safeHorizontal)
                    Group {
                        switch router.selectedTab {
                        case .home: HomeView().onExitCommand { navFocus = .home }
                        case .search: SearchScreen().padding(.horizontal, Theme.Metrics.safeHorizontal)
                        case .live: LiveScreen()
                        case .guide: GuideScreen()
                        // Identités distinctes : la section choisie n'est pas partagée entre les deux onglets.
                        case .movies: VODScreen(kind: .movies).id(VODScreen.Kind.movies)
                        case .series: VODScreen(kind: .series).id(VODScreen.Kind.series)
                        case .settings: SettingsView().padding(.horizontal, Theme.Metrics.safeHorizontal)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .focusSection()
                    .environment(\.backToTopBar, { navFocus = router.selectedTab })
                }
                // Au lancement, le focus est sur la capsule de navigation (le menu).
                .defaultFocus($navFocus, router.selectedTab)
                // Fiche par-dessus : les onglets restent en place (focus et défilement retrouvés au retour).
                .opacity(router.vodDetail == nil ? 1 : 0)
                .disabled(router.vodDetail != nil)
                .accessibilityHidden(router.vodDetail != nil)
                if let detail = router.vodDetail {
                    VStack(spacing: 0) {
                        TopBar(navFocus: $navFocus).disabled(true).accessibilityHidden(true)
                        VODDetailScreen(detail: detail)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .onExitCommand { router.vodDetail = nil }
                    .transition(.opacity)
                }
                }
                .animation(Theme.Motion.standard, value: router.vodDetail)
                .fullScreenCover(item: $router.vodItem) { item in
                    VODPlayerScreen(app: app, item: item) { router.vodItem = nil }
                        .ignoresSafeArea()
                }
            }
        }
        // Taille imposée : aucun contenu (texte long, liste) ne peut agrandir la racine.
        .frame(width: screen.size.width, height: screen.size.height)
        }
        // Écran entier (1920 × 1080) : les marges sont posées par chaque écran, l'image va au bord.
        .ignoresSafeArea()
        // Le fond est un arrière-plan : il ne doit jamais agrandir la mise en page (sinon
        // l'interface dépasse l'écran et la barre du haut disparaît).
        .background { BackdropLayer() }
        // Pas de couleur de texte globale : elle s'appliquerait aussi aux champs de saisie
        // focalisés (fond blanc système) et les rendrait illisibles. Le mode sombre suffit.
        .sheet(isPresented: $showCrashReport) {
            CrashReportSheet(report: CrashReporter.lastReport ?? "") { showCrashReport = false }
        }
        .fullScreenCover(isPresented: $router.isPlayerPresented) {
            PlayerScreen(app: app) { router.isPlayerPresented = false }
                .ignoresSafeArea()
        }
    }
}

/// Fond de l'application : lumière d'ambiance, puis illustration plein écran s'il y en a une.
/// Vue à part : un changement d'image ne redessine pas les écrans.
private struct BackdropLayer: View {
    var body: some View {
        Image("FondMinuit").resizable().ignoresSafeArea().allowsHitTesting(false)
    }
}

struct AmbientBackdrop: View {
    var color: Color
    var image: UIImage? = nil
    var body: some View { BackdropLayer() }
}

private struct TopBar: View {
    @Environment(AppModel.self) private var app
    var navFocus: FocusState<AppRouter.Tab?>.Binding

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 16) {
                MinuitMark(size: 64)
                Text("Minuit").font(Theme.Typeface.display(52))
                Spacer(minLength: 10)
                NavBar(navFocus: navFocus)
                Spacer(minLength: 10)
                TimelineView(.periodic(from: .now, by: 20)) { context in
                    Text(context.date.clockText).font(Theme.Typeface.time(32))
                }
            }
            if let notice = expiryNotice {
                Text(notice).font(Theme.Typeface.caption()).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .padding(.horizontal, 80).padding(.top, 60).padding(.bottom, 16)
    }

    private var expiryNotice: String? {
        guard let expiry = app.session?.account.expiresAt else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expiry).day ?? 0
        return days <= 14 ? "L’abonnement expire dans \(max(0, days)) j" : nil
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
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 44)).foregroundStyle(Theme.Palette.ember)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Minuit s'est fermé de façon inattendue").font(Theme.Typeface.title(36)).foregroundStyle(Theme.Palette.textPrimary)
                    Text("Prenez une photo de cet écran et envoyez-la : elle indique où l'application s'est arrêtée. \(buildLabel)")
                        .font(Theme.Typeface.body(22)).foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            ScrollView {
                Text(report.prefix(2600))
                    .font(.system(size: 24, design: .monospaced))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .focusable()
            Button { close() } label: {
                Text("Fermer").font(Theme.Typeface.label(26)).primaryText()
            }
            .buttonStyle(GlassRowButtonStyle(cornerRadius: 40, horizontalPadding: 40, verticalPadding: 14))
            .fixedSize()
        }
        .padding(60)
        .background(Theme.Palette.backdrop.ignoresSafeArea())
    }
}

/// Navigation : Recherche · Direct · Guide · Films · Séries · Réglages.
private struct NavBar: View {
    @Environment(AppRouter.self) private var router
    var navFocus: FocusState<AppRouter.Tab?>.Binding

    var body: some View {
        HStack(spacing: 6) {
            item(.home, title: "Accueil")
            item(.live, title: "Chaînes")
            item(.guide, title: "Guide")
            item(.movies, title: "Films")
            item(.series, title: "Séries")
            item(.search, title: "Recherche")
            item(.settings, title: "Réglages")
        }
    }

    private func item(_ tab: AppRouter.Tab, title: String) -> some View {
        Button {
            router.vodDetail = nil
            router.selectedTab = tab
        } label: {
            Text(title).font(Theme.Typeface.label(31)).fixedSize()
        }
        .buttonStyle(NavSegmentStyle(isSelected: router.selectedTab == tab))
        .accessibilityIdentifier("nav-\(String(describing: tab))")
        .focused(navFocus, equals: tab)
    }
}

private struct NavSegmentStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isSelected: isSelected)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .foregroundStyle(isFocused ? Theme.Palette.onFocus : (isSelected ? Theme.Palette.textPrimary : Theme.Palette.textSecondary))
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(isFocused ? Theme.Palette.focusFill : Color.clear)
                )
                .animation(Theme.Motion.quick, value: isFocused)
        }
    }
}

private struct LoadingView: View {
    let step: String

    var body: some View {
        VStack(spacing: 28) {
            MinuitMark(size: 110)
            Text("Minuit").font(Theme.Typeface.display(96)).foregroundStyle(Theme.Palette.textPrimary)
            ProgressView().tint(Theme.Palette.moon)
            Text(step).font(Theme.Typeface.label()).foregroundStyle(Theme.Palette.textSecondary)
        }
    }
}

/// Bandeau signalant un mode dégradé (serveur injoignable, cache affiché).
struct DegradedNotice: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if case .degraded(let message) = app.phase {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.Palette.ember)
                Text("\(message) Données en cache affichées.").font(Theme.Typeface.caption()).foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                Button("Réessayer") { Task { await app.refresh(silently: false) } }
            }
            .padding(.horizontal, 24).padding(.vertical, 10)
            .background(Capsule().fill(Theme.Palette.glass))
        }
    }
}
