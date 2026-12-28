import SwiftUI
import MinuitCore

/// Réglages : la liste à gauche, l'explication du réglage sélectionné à droite.
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.backToTopBar) private var backToTopBar

    enum Page: Hashable {
        case account, playback, categories, guide, replay, network, diagnostics, about
        case choice(Choice)
    }

    enum Choice: Hashable { case engine, daysAhead, paddingBefore, paddingAfter, transport, userAgent }

    /// Une ligne. `action` vide : simple information.
    struct Item: Identifiable {
        let id: String
        let title: String
        var value: String?
        let icon: String
        var help: String = ""
        var opensPage = false
        var isChecked = false
        var isEnabled = true
        var menu: [(title: String, action: () -> Void)] = []
        var action: () -> Void = {}
    }

    @State private var path: [Page] = []
    /// Ligne à retrouver en revenant à une page.
    @State private var remembered: [Page?: String] = [:]
    @State private var customURL = ""
    @FocusState private var focused: String?

    var body: some View {
        let page = path.last
        VStack(alignment: .leading, spacing: 0) {
            TitleText(text: "Réglages", size: 64, lineHeight: 72, width: 900, maxLines: 1)
            if let page {
                Text(title(of: page)).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                    .frame(height: 56).padding(.top, 20)
            }
            if page == .diagnostics {
                DiagnosticsList().padding(.top, 20)
            } else {
                split(items(of: page))
            }
        }
        .padding(.top, 20)
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .focusSection()
        .onExitCommand { back() }
        .onAppear { customURL = app.settings.customXMLTVURL }
    }

    private func split(_ items: [Item]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(items) { row($0) }
                    if path.last == .guide { customGuideField }
                }
            }
            .scrollIndicators(.hidden)
            .frame(width: 1040)
            // Sans coupe explicite, la liste se prolonge dans la marge du bas.
            .clipped()
            .padding(.bottom, Theme.Metrics.safeVertical)
            // Le texte des lignes s'aligne sur le titre ; la surface sélectionnée déborde à gauche.
            .padding(.leading, -28)
            .id(path)
            VerticalSeparator().padding(.leading, 36).padding(.bottom, 100)
            SettingHelp(item: items.first { $0.id == focused } ?? items.first)
                .padding(.leading, 60)
                .padding(.top, 20)
        }
        .padding(.top, 24)
    }

    @ViewBuilder private func row(_ item: Item) -> some View {
        if item.menu.isEmpty {
            button(item)
        } else {
            button(item).contextMenu {
                ForEach(item.menu.indices, id: \.self) { index in
                    Button(item.menu[index].title, action: item.menu[index].action)
                }
            }
        }
    }

    private func button(_ item: Item) -> some View {
        Button(action: item.action) {
            HStack(spacing: 24) {
                Text(item.title).listFont().primaryText().lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if let value = item.value {
                    Text(value).font(Theme.Typeface.body).secondaryText().lineLimit(1).truncationMode(.middle)
                }
                if item.opensPage {
                    Image(systemName: "chevron.right").font(.system(size: 28, weight: .bold)).primaryText()
                }
                if item.isChecked {
                    Image(systemName: "checkmark").font(.system(size: 28, weight: .bold)).primaryText()
                        .accessibilityLabel("Sélectionné")
                }
            }
        }
        .buttonStyle(RowButtonStyle(height: 88, separator: true))
        .disabled(!item.isEnabled)
        .focused($focused, equals: item.id)
        .accessibilityIdentifier("setting-\(item.id)")
    }

    private var customGuideField: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Guide XMLTV supplémentaire (complète les chaînes sans programme)")
                .font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
            EntryField(placeholder: "Adresse http(s) d'un guide XMLTV (.xml ou .xml.gz)", text: $customURL, keyboard: .URL, contentType: .URL) {
                app.updateSettings { $0.customXMLTVURL = customURL }
            }
            if !app.settings.customXMLTVURL.isEmpty {
                Button("Retirer ce guide") {
                    customURL = ""
                    app.updateSettings { $0.customXMLTVURL = "" }
                }
                .buttonStyle(ActionButtonStyle(compact: true))
            }
        }
        .padding(.leading, 28)
        .padding(.top, 28)
    }

    // MARK: Navigation

    private func open(_ page: Page) {
        remembered[path.last] = focused
        path.append(page)
        focus(currentItem(of: page))
    }

    private func back() {
        guard !path.isEmpty else { return backToTopBar() }
        path.removeLast()
        focus(remembered[path.last] ?? items(of: path.last).first?.id)
    }

    /// Une fois la nouvelle liste en place.
    private func focus(_ id: String?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { focused = id }
    }

    /// Ligne sélectionnée à l'ouverture : le choix actuel, sinon la première.
    private func currentItem(of page: Page) -> String? {
        let items = items(of: page)
        return (items.first { $0.isChecked } ?? items.first)?.id
    }

    private func title(of page: Page) -> String {
        switch page {
        case .account: return "Compte et serveur"
        case .playback: return "Lecture"
        case .categories: return "Catégories"
        case .guide: return "Guide TV"
        case .replay: return "Replay"
        case .network: return "Réseau et sécurité"
        case .diagnostics: return "Diagnostics"
        case .about: return "À propos"
        case .choice(.engine): return "Moteur vidéo"
        case .choice(.daysAhead): return "Jours à venir"
        case .choice(.paddingBefore): return "Marge avant le début"
        case .choice(.paddingAfter): return "Marge après la fin"
        case .choice(.transport): return "Sécurité du transport"
        case .choice(.userAgent): return "Identification du lecteur (User-Agent)"
        }
    }

    // MARK: Lignes

    private func items(of page: Page?) -> [Item] {
        switch page {
        case nil: return rootItems
        case .account: return accountItems
        case .playback: return playbackItems
        case .categories: return categoryItems
        case .guide: return guideItems
        case .replay: return replayItems
        case .network: return networkItems
        case .diagnostics: return []
        case .about: return aboutItems
        case .choice(let choice): return choiceItems(choice)
        }
    }

    private func link(_ page: Page, value: String? = nil, icon: String, help: String) -> Item {
        Item(id: title(of: page), title: title(of: page), value: value, icon: icon, help: help, opensPage: true) { open(page) }
    }

    private func toggle(_ title: String, _ isOn: Bool, icon: String, help: String, set: @escaping (Bool) -> Void) -> Item {
        Item(id: title, title: title, value: isOn ? "Activé" : "Désactivé", icon: icon, help: help) { set(!isOn) }
    }

    private func toggle(_ title: String, _ keyPath: WritableKeyPath<AppSettings, Bool>, icon: String, help: String) -> Item {
        toggle(title, app.settings[keyPath: keyPath], icon: icon, help: help) { value in
            app.updateSettings { $0[keyPath: keyPath] = value }
        }
    }

    private func info(_ title: String, _ value: String, icon: String, help: String = "") -> Item {
        Item(id: title, title: title, value: value, icon: icon, help: help.isEmpty ? value : help)
    }

    private var rootItems: [Item] {
        [
            link(.account, value: app.serverDisplayName, icon: "person.crop.circle",
                 help: "Votre abonnement, l'actualisation des chaînes et la déconnexion."),
            link(.playback, icon: "play.rectangle", help: "Zapping, qualité des chaînes et moteur vidéo."),
            link(.categories, icon: "folder", help: "Catégories affichées, leur ordre, et noms des chaînes."),
            link(.guide, icon: "calendar", help: "Source, durée et aperçu du guide des programmes."),
            link(.replay, icon: "clock.arrow.circlepath", help: "Marges ajoutées avant et après un programme en replay."),
            link(.network, icon: "network", help: "Chiffrement, certificats et relais des flux."),
            link(.diagnostics, icon: "stethoscope", help: "État du lecteur, caches et journal technique."),
            link(.about, value: buildLabel, icon: "info.circle", help: "La télévision en direct, sans détour."),
        ]
    }

    private var accountItems: [Item] {
        var items: [Item] = []
        if let account = app.session?.account {
            items = [
                info("Serveur", app.serverDisplayName, icon: "server.rack"),
                info("Connexion", app.isSecureConnection ? "Chiffrée (HTTPS)" : "Non chiffrée (HTTP)", icon: app.isSecureConnection ? "lock" : "lock.open"),
                info("Statut", account.status == .active ? "Actif" : account.status.rawValue, icon: "person.crop.circle"),
                info("Expiration", account.expiresAt?.formatted(date: .long, time: .omitted) ?? "Illimitée", icon: "calendar"),
                info("Connexions", "\(account.activeConnections ?? 0) / \(account.maxConnections.map(String.init) ?? "?")", icon: "tv",
                     help: "Lectures en cours et lectures simultanées autorisées par l'abonnement."),
                info("Formats autorisés", account.allowedFormats.map(\.rawValue).sorted().joined(separator: ", "), icon: "film"),
            ]
            if account.isTrial { items.append(info("Type", "Essai", icon: "hourglass")) }
        }
        if let date = app.catalogUpdatedAt {
            items.append(info("Catalogue", "\(app.library.channels.count) chaînes · \(date.formatted(date: .abbreviated, time: .shortened))", icon: "list.bullet"))
        }
        items.append(Item(id: "refresh", title: "Actualiser le compte et les chaînes", icon: "arrow.clockwise",
                          help: "Redemande au fournisseur l'état du compte et la liste des chaînes.") {
            Task { await app.refresh(silently: false) }
        })
        items.append(Item(id: "signout", title: "Se déconnecter", icon: "rectangle.portrait.and.arrow.right",
                          help: "Oublie ce compte et revient à l'écran de connexion.") { app.signOut() })
        return items
    }

    private var playbackItems: [Item] {
        [
            toggle("Reprendre la dernière chaîne au lancement", \.resumeLastChannelOnLaunch, icon: "power",
                   help: "Minuit s'ouvre directement sur la dernière chaîne regardée."),
            toggle("Bandeau d'information au zapping", \.showInfoOnZap, icon: "rectangle.bottomthird.inset.filled",
                   help: "Affiche la chaîne et son programme quelques secondes à chaque changement."),
            toggle("Inverser haut / bas pour zapper", \.invertZapDirection, icon: "arrow.up.arrow.down",
                   help: "Échange les directions de la télécommande pour la chaîne précédente et la suivante."),
            toggle("Faire correspondre fréquence et plage dynamique", \.matchContentFrameRate, icon: "tv",
                   help: "Le téléviseur s'adapte à la fréquence d'images et à la plage dynamique du programme."),
            toggle("Qualité automatique", \.adaptiveQuality, icon: "wand.and.stars",
                   help: "Passe d'une version à l'autre d'une chaîne (HD, FHD, 4K) selon la connexion."),
            link(.choice(.engine), value: app.settings.enginePreference.displayName, icon: "gearshape", help: engineHelp),
        ]
    }

    private var engineHelp: String {
        "Automatique : AetherEngine en MPEG-TS, puis AVPlayer en HLS en cas d'échec. Moteurs présents dans cette version : "
            + EngineFactory.availableKinds.map(\.displayName).sorted().joined(separator: ", ") + "."
    }

    private var categoryItems: [Item] {
        let rank = Dictionary(uniqueKeysWithValues: app.preferences.categoryOrder.enumerated().map { ($1, $0) })
        let categories = app.library.categories.sorted { (rank[$0.id] ?? Int.max, $0.serverOrder) < (rank[$1.id] ?? Int.max, $1.serverOrder) }
        return [
            toggle("Masquer les contenus pour adultes", app.preferences.hideAdultContent, icon: "eye.slash",
                   help: "Retire ces catégories des chaînes, des films, des séries et de la recherche.") { app.setHideAdult($0) },
            toggle("Regrouper les versions d'une chaîne", app.preferences.groupVariants, icon: "rectangle.stack",
                   help: "Une seule ligne par chaîne pour ses versions HD, FHD et 4K.") { app.setGroupVariants($0) },
            toggle("Noms de chaînes simplifiés", \.cleanChannelNames, icon: "textformat",
                   help: "Affiche les noms sans « FR: » ni « FHD »."),
        ] + categories.map { category in
            let hidden = app.preferences.hiddenCategories.contains(category.id)
            return Item(id: "category-\(category.id.rawValue)", title: category.name, value: hidden ? "Masquée" : "Affichée",
                        icon: hidden ? "eye.slash" : "eye",
                        help: "OK : afficher ou masquer la catégorie. Appui long : la déplacer.",
                        menu: [("Monter", { app.moveCategory(category.id, by: -1) }),
                               ("Descendre", { app.moveCategory(category.id, by: 1) }),
                               ("Tout en haut", { app.moveCategory(category.id, by: -10_000) })]) {
                app.setCategoryHidden(category.id, hidden: !hidden)
            }
        }
    }

    private var guideItems: [Item] {
        let importing = app.epg.isImportingXMLTV
        var items = [
            toggle("Utiliser le guide XMLTV complet", \.useXMLTV, icon: "calendar",
                   help: "Télécharge le guide complet du fournisseur, plus riche que le guide chaîne par chaîne."),
            link(.choice(.daysAhead), value: "\(app.settings.epgDaysAhead) j", icon: "calendar.badge.plus",
                 help: "Nombre de jours de programmes conservés dans le guide."),
            toggle("Aperçu vidéo dans le guide", \.guidePreview, icon: "play.rectangle",
                   help: "La chaîne sélectionnée joue sans le son en haut du guide."),
            info("Programmes en mémoire", "\(app.epg.index.programmeCount) sur \(app.epg.index.channelCount) chaînes", icon: "list.bullet",
                 help: app.epg.lastImportSummary ?? ""),
        ]
        if let date = app.epg.lastFullRefresh {
            items.append(info("Dernier import complet", date.formatted(date: .abbreviated, time: .shortened), icon: "clock",
                              help: app.epg.lastImportSummary ?? ""))
        }
        items.append(Item(id: "refresh-guide", title: importing ? "Import en cours…" : "Actualiser le guide maintenant",
                          icon: "arrow.clockwise", help: app.epg.lastImportSummary ?? "Télécharge de nouveau le guide complet.",
                          isEnabled: !importing) { app.epg.refreshFullIfNeeded(force: true) })
        return items
    }

    private var replayItems: [Item] {
        let help = "Le replay est proposé sur les chaînes archivées, dans la durée annoncée par le fournisseur, et demandé directement (format MPEG-TS, comme le lecteur web)."
        return [
            link(.choice(.paddingBefore), value: "\(Int(app.settings.catchup.paddingBefore / 60)) min", icon: "backward.end", help: help),
            link(.choice(.paddingAfter), value: "\(Int(app.settings.catchup.paddingAfter / 60)) min", icon: "forward.end", help: help),
        ]
    }

    private static let httpWarning = "En HTTP, identifiant et mot de passe circulent en clair dans les URL Xtream (limite du protocole). Ils ne sont jamais écrits dans les journaux de l'application."

    private var networkItems: [Item] {
        [
            link(.choice(.transport), value: Self.transportNames.first { $0.policy == app.settings.transportSecurity }?.name, icon: "lock",
                 help: Self.httpWarning),
            link(.choice(.userAgent), value: app.settings.userAgentPreset.displayName, icon: "person.text.rectangle",
                 help: "Nom sous lequel Minuit se présente au fournisseur."),
            toggle("Relais local des flux", \.streamRelay, icon: "arrow.triangle.swap",
                   help: "Le lecteur passe par un petit relais dans l'Apple TV, qui va chercher le flux, répare les redirections du fournisseur et coupe le flux précédent avant d'ouvrir le suivant. À désactiver seulement si une chaîne ne se lance plus."),
            toggle("Accepter les certificats non vérifiés du fournisseur", \.acceptInvalidStreamCertificates, icon: "checkmark.shield",
                   help: "Certains fournisseurs redirigent leurs flux vers une adresse HTTPS dont le certificat n'est pas reconnu par tvOS : sans ce réglage, ces chaînes ne se lancent pas. Contrepartie : l'identité du serveur n'est plus vérifiée pour ces connexions."),
        ]
    }

    private var aboutItems: [Item] {
        [
            info("Version", buildLabel, icon: "info.circle", help: "La télévision en direct, sans détour."),
            Item(id: "minuit", title: "Minuit", icon: "tv",
                 help: "Minuit, lecteur de télévision en direct pour Xtream Codes. Aucun contenu n'est fourni par l'application."),
            Item(id: "components", title: "Composants", icon: "shippingbox",
                 help: "AetherEngine (LGPL-3.0 avec exception App Store) et FFmpeg (LGPL), liés dynamiquement. Sources : github.com/superuser404notfound/AetherEngine. Police Manrope (licence OFL)."),
        ]
    }

    // MARK: Choix

    private static let transportNames: [(policy: TransportSecurityPolicy, name: String)] = [
        (.allowHTTP, "Autoriser HTTP"), (.preferHTTPS, "Préférer HTTPS"), (.requireHTTPS, "Exiger HTTPS"),
    ]

    private func choiceItems(_ choice: Choice) -> [Item] {
        switch choice {
        case .engine:
            return EnginePreference.allCases.map { value in
                option(value.displayName, value == app.settings.enginePreference, icon: "gearshape", help: engineHelp) { $0.enginePreference = value }
            }
        case .daysAhead:
            return [1, 2, 3, 5, 7].map { days in
                option("\(days) j", days == app.settings.epgDaysAhead, icon: "calendar.badge.plus",
                       help: "Nombre de jours de programmes conservés dans le guide.") { $0.epgDaysAhead = days }
            }
        case .paddingBefore:
            return [0, 1, 2, 5].map { minutes in
                option("\(minutes) min", minutes == Int(app.settings.catchup.paddingBefore / 60), icon: "backward.end",
                       help: "Le replay commence un peu avant l'heure annoncée.") { $0.catchup.paddingBefore = Double(minutes) * 60 }
            }
        case .paddingAfter:
            return [0, 2, 5, 10, 15].map { minutes in
                option("\(minutes) min", minutes == Int(app.settings.catchup.paddingAfter / 60), icon: "forward.end",
                       help: "Le replay se poursuit un peu après la fin annoncée.") { $0.catchup.paddingAfter = Double(minutes) * 60 }
            }
        case .transport:
            return Self.transportNames.map { entry in
                option(entry.name, entry.policy == app.settings.transportSecurity, icon: "lock", help: Self.httpWarning) { $0.transportSecurity = entry.policy }
            }
        case .userAgent:
            return UserAgentPreset.allCases.map { value in
                option(value.displayName, value == app.settings.userAgentPreset, icon: "person.text.rectangle",
                       help: "Nom sous lequel Minuit se présente au fournisseur.") { $0.userAgentPreset = value }
            }
        }
    }

    /// Un choix : l'applique et revient à la page précédente.
    private func option(_ title: String, _ isSelected: Bool, icon: String, help: String, apply: @escaping (inout AppSettings) -> Void) -> Item {
        Item(id: title, title: title, icon: icon, help: help, isChecked: isSelected) {
            app.updateSettings(apply)
            back()
        }
    }
}

/// Zone de droite : pictogramme, nom et explication du réglage sélectionné.
private struct SettingHelp: View {
    let item: SettingsView.Item?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let item {
                Image(systemName: item.icon).font(.system(size: 120, weight: .regular))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .frame(height: 150, alignment: .leading)
                    .accessibilityHidden(true)
                Text(item.title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 32)
                Text(item.help).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
                    .lineSpacing(2).padding(.top, 20)
            }
        }
        .frame(width: 640, alignment: .leading)
    }
}

/// Diagnostics, sur toute la largeur : le journal se lit (et se photographie) d'un coup d'œil.
private struct DiagnosticsList: View {
    @Environment(AppModel.self) private var app
    @State private var entries: [DiagnosticsLog.Entry] = []
    @FocusState private var first: Bool

    var body: some View {
        let stats = app.playback.statistics
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                row("Version", buildLabel).focused($first)
                if let crash = CrashReporter.lastReport {
                    row("Dernière fermeture inattendue", String(crash.prefix(2000)), monospaced: true)
                }
                row("Moteur actif", app.playback.activeAttempt?.description ?? "—")
                row("Détail", app.playback.technicalSummary)
                if let failure = app.playback.failureDetail, !failure.isEmpty {
                    row("Dernier échec", failure, monospaced: true)
                }
                row("Démarrages", "\(stats.tunes)")
                row("Première image (médiane)", stats.medianFirstFrame.map { String(format: "%.2f s", $0) } ?? "—")
                row("Reconnexions / replis / échecs", "\(stats.recoveries) / \(stats.fallbacks) / \(stats.failures)")
                Button("Vider les caches (catalogue, guide, logos)") { app.clearCaches() }
                    .buttonStyle(ActionButtonStyle(compact: true))
                    .padding(.leading, 28).padding(.vertical, 24)
                Text("Journal (secrets masqués, plus récent en premier)").font(Theme.Typeface.bodyStrong)
                    .foregroundStyle(Theme.Palette.textPrimary).padding(.leading, 28).padding(.bottom, 8)
                if entries.isEmpty {
                    Text("Journal vide.").font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary).padding(.leading, 28)
                }
                ForEach(entries.reversed()) { entry in
                    row("\(entry.date.formatted(date: .omitted, time: .standard)) · \(entry.level.rawValue) · \(entry.category)",
                        entry.message, monospaced: true)
                }
            }
        }
        .scrollIndicators(.hidden)
        .clipped()
        .padding(.bottom, Theme.Metrics.safeVertical)
        .padding(.horizontal, -28)
        .onAppear {
            entries = DiagnosticsLog.shared.snapshot()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { first = true }
        }
    }

    /// Rangée focalisable (indispensable pour faire défiler l'écran à la télécommande).
    private func row(_ label: String, _ value: String, monospaced: Bool = false) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(Theme.Typeface.small).secondaryText()
                Text(value)
                    .font(monospaced ? .system(size: 24, design: .monospaced) : Theme.Typeface.meta)
                    .primaryText()
                    .lineLimit(12)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(RowButtonStyle(height: nil))
    }
}
