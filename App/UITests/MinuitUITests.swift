import XCTest

/// Tests d'interface tvOS sur simulateur, en mode démonstration (`-uitest`) :
/// serveur Xtream simulé, vidéo locale. Ils vérifient la navigation au focus et que
/// l'application ne se ferme pas sur les parcours principaux. Ils ne prouvent rien sur
/// le rendu vidéo réel : le simulateur n'est pas une Apple TV.
///
/// Les lignes « [MINUIT-UITEST] » sont reprises dans le journal de la CI.
@MainActor
final class MinuitUITests: XCTestCase {
    private var app: XCUIApplication!
    private var remote: XCUIRemote { XCUIRemote.shared }

    override nonisolated func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-uitest"] + extra
        app.launch()
    }

    private var focused: XCUIElement {
        app.descendants(matching: .any).element(matching: NSPredicate(format: "hasFocus == true"))
    }

    private func focusedID() -> String {
        let element = focused
        return element.exists ? (element.identifier.isEmpty ? "«\(element.label)»" : element.identifier) : "<aucun>"
    }

    private func press(_ button: XCUIRemote.Button, times: Int = 1) {
        for _ in 0..<times {
            remote.press(button)
            Thread.sleep(forTimeInterval: 0.45)
        }
    }

    private func log(_ message: String) {
        print("[MINUIT-UITEST] \(name) — \(message)")
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func assertRunning(_ step: String) {
        let state = app.state
        log("après « \(step) » : état \(state.rawValue), focus \(state == .runningForeground ? focusedID() : "-")")
        XCTAssertEqual(state, .runningForeground, "L'application s'est fermée : \(step)")
    }

    /// Vérifie qu'un élément est réellement dans l'écran (le focus seul ne le prouve pas).
    private func assertOnScreen(_ element: XCUIElement, _ what: String) {
        let screen = app.windows.firstMatch.frame
        let frame = element.frame
        log("\(what) : cadre \(frame), écran \(screen)")
        XCTAssertTrue(screen.contains(frame), "\(what) hors de l'écran : \(frame)")
    }

    private func waitForCatalog() {
        let onAir = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'onair-'")).firstMatch
        XCTAssertTrue(onAir.waitForExistence(timeout: 30), "catalogue de démonstration absent")
    }

    /// Menu natif de tvOS, dans l'ordre.
    private static let tabs = ["Accueil", "Chaînes", "Guide", "Films et séries", "Recherche", "Réglages"]

    private var focusedTab: Int? { Self.tabs.firstIndex { focusedID() == "«\($0)»" } }

    /// Onglet du menu, par son titre.
    private func tab(_ title: String) -> XCUIElement { app.tabBars.buttons[title].firstMatch }

    private func assertOnMenu(_ message: String) {
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertNotNil(focusedTab, "\(message) (focus \(focusedID()))")
    }

    /// Ouvre un onglet depuis le menu du haut ; le focus reste sur le menu.
    private func openTab(_ title: String) {
        var n = 0
        while focusedTab == nil && n < 4 { press(.menu); Thread.sleep(forTimeInterval: 0.4); n += 1 }
        guard let start = focusedTab, let target = Self.tabs.firstIndex(of: title) else {
            return XCTFail("menu inaccessible, focus \(focusedID())")
        }
        press(target > start ? .right : .left, times: abs(target - start))
        XCTAssertEqual(focusedTab, target, "onglet introuvable")
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// Appuie jusqu'à ce que le focus porte un identifiant commençant par `prefix`.
    @discardableResult
    private func move(_ button: XCUIRemote.Button, until prefix: String, max: Int = 8) -> Bool {
        var n = 0
        while !focusedID().hasPrefix(prefix) && n < max { press(button); n += 1 }
        return focusedID().hasPrefix(prefix)
    }

    /// Écran Chaînes, focus dans la liste « Toutes les chaînes ».
    private func focusChannelList() {
        openTab("Chaînes")
        move(.down, until: "sidebar-", max: 1)
        if !focusedID().hasPrefix("sidebar-") { move(.left, until: "sidebar-", max: 3) }
        move(.up, until: "sidebar-Toutes les chaînes")
        XCTAssertEqual(focusedID(), "sidebar-Toutes les chaînes", "les catégories doivent être atteignables")
        XCTAssertTrue(move(.right, until: "channel-", max: 2), "la liste des chaînes doit être atteignable")
    }

    /// Retour jusqu'à la fermeture du lecteur (sans panneau ouvert, aucun élément n'y a le focus).
    private func leavePlayer() {
        var n = 0
        while focusedID() == "<aucun>" && n < 4 { press(.menu); Thread.sleep(forTimeInterval: 1.5); n += 1 }
    }

    // MARK: Accueil

    func testLaunchLandsOnMenu() {
        launch()
        waitForCatalog()
        Thread.sleep(forTimeInterval: 1)
        screenshot("01-lancement")
        assertOnMenu("au lancement, le focus doit être sur le menu")
        assertOnScreen(tab("Accueil"), "menu au lancement")
        assertOnScreen(tab("Réglages"), "fin du menu au lancement")
    }

    /// Le direct joue en fond, suit la chaîne sélectionnée, et passe en plein écran.
    func testHome() {
        // Toutes les captures de l'accueil sont voulues, même après un écart.
        continueAfterFailure = true
        launch(["-demoLastChannel"])
        waitForCatalog()
        Thread.sleep(forTimeInterval: 4)
        screenshot("02-accueil-direct")
        press(.down)
        XCTAssertEqual(focusedID(), "home-play", "« Plein écran » est sous le menu")
        screenshot("02-accueil-plein-ecran")
        press(.down)
        XCTAssertTrue(focusedID().hasPrefix("onair-"), "la rangée « Mes chaînes » doit être focalisable")
        for step in 1...6 {
            Thread.sleep(forTimeInterval: step == 2 ? 5 : 0.8)
            log("carte \(step) : focus \(focusedID())")
            screenshot("03-accueil-carte-\(step)")
            press(.right)
        }
        press(.down)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(focusedID().hasPrefix("onair-"), "une rangée par thème suit « Mes chaînes »")
        screenshot("04-accueil-rangees")
        press(.up)
        Thread.sleep(forTimeInterval: 1)
        screenshot("04-accueil-remonte")
        press(.down)
        Thread.sleep(forTimeInterval: 1)
        press(.menu)
        assertOnMenu("Retour depuis l'accueil doit mener au menu")
        Thread.sleep(forTimeInterval: 1)
        screenshot("04-accueil-retour-menu")
        assertOnScreen(tab("Accueil"), "menu après Retour")
        press(.down)
        if focusedID() != "home-play" { move(.up, until: "home-play", max: 3) }
        press(.select)
        Thread.sleep(forTimeInterval: 5)
        assertRunning("Plein écran")
        screenshot("05-accueil-lecture")
        leavePlayer()
        XCTAssertEqual(focusedID(), "home-play", "Retour du lecteur rend le focus au bouton")
        Thread.sleep(forTimeInterval: 4)
        log("retour du lecteur : focus \(focusedID())")
        screenshot("06-accueil-retour-lecteur")
        move(.right, until: "home-programmes", max: 2)
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        assertRunning("Programmes")
        screenshot("07-accueil-programmes")
    }

    // MARK: Chaînes et lecteur

    func testOpenChannelAndUseControls() {
        launch()
        waitForCatalog()
        focusChannelList()
        screenshot("10-chaines")
        press(.select)
        Thread.sleep(forTimeInterval: 3)
        assertRunning("ouverture d'une chaîne (clic central)")
        screenshot("11-lecteur-bandeau")
        press(.select)
        Thread.sleep(forTimeInterval: 1)
        assertRunning("commandes du lecteur (clic central)")
        screenshot("12-lecteur-commandes")
        for _ in 1...6 {
            press(.right)
            log("commandes du lecteur : focus \(focusedID())")
        }
        XCTAssertEqual(focusedID(), "«Plus»", "tous les boutons doivent être atteignables")
        press(.select)
        Thread.sleep(forTimeInterval: 1)
        screenshot("13-lecteur-plus")
        press(.menu)
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertEqual(focusedID(), "«Plus»", "Retour ferme le menu et rend le focus à « Plus »")
        press(.left, times: 3)
        XCTAssertEqual(focusedID(), "«Audio et informations»")
        // La vidéo de démonstration (19 s) reboucle pendant l'attente : la sélection ne doit pas bouger.
        Thread.sleep(forTimeInterval: 20)
        XCTAssertEqual(focusedID(), "«Audio et informations»", "un changement d'état du flux ne déplace pas la sélection")
        press(.select)
        Thread.sleep(forTimeInterval: 3)
        screenshot("14-lecteur-audio-informations")
        press(.menu)
        press(.left)
        Thread.sleep(forTimeInterval: 1)
        screenshot("15-lecteur-chaines")
        press(.menu)
        assertRunning("fermeture des panneaux (Retour)")
        press(.playPause)
        Thread.sleep(forTimeInterval: 4)
        screenshot("16-lecteur-pause")
        press(.playPause)
        press(.down)
        Thread.sleep(forTimeInterval: 3)
        assertRunning("zapping (▼)")
        leavePlayer()
        assertRunning("fermeture du lecteur (Retour)")
        screenshot("17-retour-liste")
    }

    /// Appareil déjà utilisé : liste défilée ; le menu doit rester visible et atteignable.
    func testTopBarStaysVisibleWithScrolledList() {
        launch(["-demoLastChannel"])
        waitForCatalog()
        focusChannelList()
        move(.down, until: "channel-501", max: 12)
        Thread.sleep(forTimeInterval: 3)
        screenshot("18-chaines-defilees")
        assertOnScreen(tab("Chaînes"), "menu, liste défilée")
        press(.menu)
        XCTAssertTrue(focusedID().hasPrefix("sidebar-"), "Retour depuis la liste doit ramener aux catégories")
        press(.down, times: 3)
        Thread.sleep(forTimeInterval: 1)
        screenshot("19-chaines-categorie")
        press(.menu)
        assertOnMenu("Retour depuis les catégories doit mener au menu")
    }

    /// Aperçu vidéo dans la fiche de la chaîne, puis plein écran sans rechargement.
    func testPreviewThenFullScreen() {
        launch()
        waitForCatalog()
        focusChannelList()
        press(.down)
        Thread.sleep(forTimeInterval: 5)
        assertRunning("aperçu vidéo dans la fiche")
        screenshot("20-chaines-apercu")
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        assertRunning("passage en plein écran")
        screenshot("21-plein-ecran-depuis-apercu")
        press(.menu)
        Thread.sleep(forTimeInterval: 1)
        press(.menu)
        Thread.sleep(forTimeInterval: 2)
        assertRunning("retour à la liste")
    }

    /// Replay depuis le panneau des programmes (▶), sur une chaîne avec archive.
    func testReplayFromProgrammePanel() {
        launch()
        waitForCatalog()
        focusChannelList()
        press(.select)
        Thread.sleep(forTimeInterval: 5)
        assertRunning("ouverture de la chaîne")
        press(.right)
        Thread.sleep(forTimeInterval: 2)
        screenshot("22-lecteur-programmes")
        press(.up)
        press(.select)
        Thread.sleep(forTimeInterval: 7)
        assertRunning("lancement d'un replay")
        press(.select)
        Thread.sleep(forTimeInterval: 1)
        screenshot("23-replay-transport")
        XCTAssertTrue(app.staticTexts["Replay"].exists, "le replay doit être en cours")
    }

    // MARK: Guide

    /// Début et fin (minutes) de la case focalisée, lus dans « Titre, 20:50 – 21:45 ».
    private func focusedSlot() -> (start: Int, end: Int)? {
        let times = focusedID().split(whereSeparator: { !$0.isNumber && $0 != ":" }).filter { $0.count == 5 && $0.contains(":") }
            .map { time in time.split(separator: ":").compactMap { Int($0) } }.filter { $0.count == 2 }.map { $0[0] * 60 + $0[1] }
        return times.count >= 2 ? (times[times.count - 2], times[times.count - 1]) : nil
    }

    /// Chaque appui mène à la case voisine : jamais de saut de plusieurs heures.
    private func assertGuideStepsAreContiguous(_ button: XCUIRemote.Button, count: Int) {
        if focusedSlot() == nil { press(button) }
        for step in 1...count {
            guard let before = focusedSlot() else { return XCTFail("case sans horaires : \(focusedID())") }
            press(button)
            Thread.sleep(forTimeInterval: 0.6)
            log("guide, appui \(step) : focus \(focusedID())")
            // Fin des données de démonstration (« Non communiqué »).
            guard let after = focusedSlot() else { XCTAssertGreaterThan(step, 3); return }
            if button == .left {
                XCTAssertEqual(after.end, before.start, "la case de gauche précède la case quittée")
            } else {
                XCTAssertEqual(after.start, before.end, "la case de droite suit la case quittée")
            }
        }
    }

    func testGuideLayout() {
        launch()
        waitForCatalog()
        openTab("Guide")
        screenshot("30-guide-ouverture")
        press(.down, times: 4)
        Thread.sleep(forTimeInterval: 3)
        assertRunning("guide")
        screenshot("31-guide")
        press(.right, times: 3)
        Thread.sleep(forTimeInterval: 1)
        screenshot("32-guide-plus-tard")
        press(.select)
        Thread.sleep(forTimeInterval: 1.5)
        log("fiche programme : focus \(focusedID())")
        screenshot("33-guide-fiche-programme")
        XCTAssertTrue(focusedID().contains("Regarder"), "la fiche doit s'ouvrir sur une action")
        press(.menu)
        Thread.sleep(forTimeInterval: 1)
        log("retour de la fiche : focus \(focusedID())")
        press(.left, times: 4)
        Thread.sleep(forTimeInterval: 1)
        screenshot("34-guide-gauche")
        press(.down, times: 6)
        Thread.sleep(forTimeInterval: 1)
        screenshot("35-guide-bas-gauche")
        press(.menu)
        Thread.sleep(forTimeInterval: 1)
        assertOnMenu("Retour depuis la grille doit mener au menu")
        assertOnScreen(tab("Guide"), "menu sur le guide")
    }

    /// La fenêtre du guide (12 h) glisse au bord : la case focalisée ne doit pas changer d'heure.
    func testGuideWindowSlidesWithoutJump() {
        executionTimeAllowance = 180
        launch()
        waitForCatalog()
        openTab("Guide")
        press(.down, times: 3)
        Thread.sleep(forTimeInterval: 1)
        // La fenêtre commence 1 h 30 avant maintenant, puis finit 10 h 30 après.
        assertGuideStepsAreContiguous(.left, count: 5)
        screenshot("36-guide-bord-gauche")
        assertGuideStepsAreContiguous(.right, count: 17)
        screenshot("37-guide-bord-droit")
    }

    // MARK: Films et séries

    /// Films : rangées, fiche, lecture de la vidéo locale, retour à la fiche puis à l'affiche.
    func testMoviesDetailAndPlayback() {
        launch()
        waitForCatalog()
        openTab("Films et séries")
        let poster = app.descendants(matching: .any)["vod-m9001"].firstMatch
        XCTAssertTrue(poster.waitForExistence(timeout: 15), "films de démonstration absents")
        screenshot("40-films")
        XCTAssertTrue(move(.down, until: "vod-m", max: 4), "les affiches doivent être atteignables")
        Thread.sleep(forTimeInterval: 1)
        screenshot("41-films-affiche")
        move(.left, until: "vod-m9001", max: 9)
        press(.right)
        Thread.sleep(forTimeInterval: 0.5)
        screenshot("42-films-sans-affiche")
        press(.left)
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        assertRunning("ouverture de la fiche")
        screenshot("43-fiche-film")
        XCTAssertEqual(focusedID(), "vod-play", "la fiche doit s'ouvrir sur « Regarder »")
        press(.select)
        Thread.sleep(forTimeInterval: 5)
        assertRunning("lecture du film")
        press(.up)
        screenshot("44-lecteur-film")
        press(.down)
        Thread.sleep(forTimeInterval: 1)
        screenshot("45-lecteur-film-pistes")
        // Retour : panneau, informations, puis lecteur (ou directement le lecteur en cas d'échec).
        let player = app.descendants(matching: .any)["vod-player"]
        var n = 0
        while player.exists && n < 4 { press(.menu); Thread.sleep(forTimeInterval: 0.6); n += 1 }
        Thread.sleep(forTimeInterval: 1.5)
        assertRunning("fermeture du lecteur")
        XCTAssertFalse(player.exists, "le lecteur doit se fermer avec Retour")
        screenshot("46-fiche-film-retour")
        press(.menu)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(focusedID().hasPrefix("vod-m"), "Retour depuis la fiche doit rendre le focus à l'affiche")
        press(.menu)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(focusedID(), "vod-categories", "Retour depuis les affiches mène au bouton Catégories")
        press(.select)
        Thread.sleep(forTimeInterval: 1)
        screenshot("47-films-categories")
        XCTAssertTrue(focusedID().hasPrefix("vod-category-"), "la liste des catégories prend le focus")
        press(.select)
        Thread.sleep(forTimeInterval: 1.5)
        screenshot("48-films-grille")
        XCTAssertTrue(focusedID().hasPrefix("vod-m"), "la grille prend le focus")
        press(.menu)
        press(.menu)
        press(.menu)
        assertOnMenu("Retour jusqu'au menu")
    }

    func testSeriesDetail() {
        launch()
        waitForCatalog()
        openTab("Films et séries")
        press(.down)
        press(.right)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(app.descendants(matching: .any)["vod-s77"].firstMatch.waitForExistence(timeout: 15), "séries absentes")
        XCTAssertTrue(move(.down, until: "vod-s", max: 3))
        screenshot("50-series")
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        screenshot("51-fiche-serie")
        XCTAssertEqual(focusedID(), "vod-play")
        press(.right)
        press(.down)
        Thread.sleep(forTimeInterval: 0.5)
        screenshot("52-fiche-serie-episodes")
        assertRunning("fiche de série")
    }

    // MARK: Recherche, réglages, connexion

    func testSearch() {
        launch()
        waitForCatalog()
        openTab("Recherche")
        press(.down)
        Thread.sleep(forTimeInterval: 1)
        screenshot("60-recherche")
        assertOnScreen(tab("Recherche"), "menu sur la recherche")
    }

    func testSettingsAndLogin() {
        launch()
        waitForCatalog()
        openTab("Réglages")
        press(.down)
        XCTAssertTrue(focusedID().hasPrefix("setting-"), "la liste des réglages doit être sous le menu")
        move(.down, until: "setting-Lecture")
        screenshot("61-reglages")
        press(.select)
        Thread.sleep(forTimeInterval: 0.7)
        screenshot("62-reglages-lecture")
        press(.select)
        screenshot("63-reglages-lecture-activee")
        press(.down, times: 5)
        press(.select)
        Thread.sleep(forTimeInterval: 0.7)
        screenshot("64-reglages-choix")
        press(.menu)
        press(.menu)
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertEqual(focusedID(), "setting-Lecture", "Retour doit retrouver la ligne d'origine")
        move(.down, until: "setting-Catégories")
        press(.select)
        Thread.sleep(forTimeInterval: 0.7)
        press(.down, times: 3)
        screenshot("65-reglages-categories")
        press(.menu)
        Thread.sleep(forTimeInterval: 0.5)
        move(.down, until: "setting-Guide TV")
        press(.select)
        Thread.sleep(forTimeInterval: 0.7)
        press(.down, times: 6)
        screenshot("66-reglages-guide")
        press(.menu)
        Thread.sleep(forTimeInterval: 0.5)
        move(.down, until: "setting-Diagnostics")
        press(.select)
        Thread.sleep(forTimeInterval: 1)
        screenshot("67-diagnostics")
        assertOnScreen(tab("Réglages"), "menu sur l'écran Diagnostics")
        press(.menu)
        Thread.sleep(forTimeInterval: 0.5)
        move(.up, until: "setting-Compte et serveur")
        press(.select)
        Thread.sleep(forTimeInterval: 0.7)
        screenshot("68-reglages-compte")
        move(.down, until: "setting-signout", max: 12)
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        screenshot("69-connexion")
        press(.select)
        Thread.sleep(forTimeInterval: 2)
        screenshot("70-connexion-clavier")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "OK sur un champ doit ouvrir le clavier")
    }
}
