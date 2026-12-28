Captures Codemagic 2 — commit 32020f40099f0cb3a07f541bcc3f1cfba49d4430

```
[MINUIT-UITEST] -[MinuitUITests testBackNavigationReachesMenu] — focus dans la liste : channel-101
[MINUIT-UITEST] -[MinuitUITests testBackNavigationReachesMenu] — après « Retour depuis la liste des chaînes » : état 4, focus sidebar-Toutes les chaînes
[MINUIT-UITEST] -[MinuitUITests testBackNavigationReachesMenu] — après « Retour depuis les catégories » : état 4, focus nav-live
Test Case '-[MinuitUITests.MinuitUITests testBackNavigationReachesMenu]' passed (55.978 seconds).
[MINUIT-UITEST] -[MinuitUITests testDiagnosticsLayout] — capsule : nav-settings
[MINUIT-UITEST] -[MinuitUITests testDiagnosticsLayout] — après « ouverture des diagnostics » : état 4, focus «Moteur actif, —»
[MINUIT-UITEST] -[MinuitUITests testDiagnosticsLayout] — capsule de navigation sur l'écran Diagnostics : cadre (1402.5, 74.5, 137.5, 42.5), écran (0.0, 0.0, 1920.0, 1080.0)
Test Case '-[MinuitUITests.MinuitUITests testDiagnosticsLayout]' passed (22.517 seconds).
[MINUIT-UITEST] -[MinuitUITests testGuideLayout] — après « guide » : état 4, focus «»
[MINUIT-UITEST] -[MinuitUITests testGuideLayout] — navigation sur le guide : cadre (815.5, 62.5, 119.5, 66.5), écran (0.0, 0.0, 1920.0, 1080.0)
Test Case '-[MinuitUITests.MinuitUITests testGuideLayout]' passed (15.374 seconds).
[MINUIT-UITEST] -[MinuitUITests testLaunchLandsOnMenu] — focus au lancement : nav-live
[MINUIT-UITEST] -[MinuitUITests testLaunchLandsOnMenu] — capsule de navigation au lancement : cadre (655.5, 62.5, 154.0, 66.5), écran (0.0, 0.0, 1920.0, 1080.0)
Test Case '-[MinuitUITests.MinuitUITests testLaunchLandsOnMenu]' passed (6.677 seconds).
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — focus dans les rangées : vod-m9003
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — après « ouverture de la fiche » : état 4, focus vod-play
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — après « lecture du film » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — après « fermeture du lecteur » : état 4, focus vod-play
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — après « fermeture de la fiche » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testMoviesDetailAndPlayback] — capsule de navigation après la fiche : cadre (941.0, 62.5, 108.5, 66.5), écran (0.0, 0.0, 1920.0, 1080.0)
Test Case '-[MinuitUITests.MinuitUITests testMoviesDetailAndPlayback]' passed (34.469 seconds).
[MINUIT-UITEST] -[MinuitUITests testOnAirGrid] — focus au premier appui vers le bas : onair-101
[MINUIT-UITEST] -[MinuitUITests testOnAirGrid] — navigation, rangée défilée : cadre (671.5, 74.5, 122.0, 42.5), écran (0.0, 0.0, 1920.0, 1080.0)
Test Case '-[MinuitUITests.MinuitUITests testOnAirGrid]' passed (24.880 seconds).
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — focus dans la liste : channel-101
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « ouverture d'une chaîne (clic central) » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « commandes du lecteur (clic central) » : état 4, focus «Pause»
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « déplacement dans les commandes » : état 4, focus «Chaînes»
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « fermeture des commandes (Retour) » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « zapping (▼) » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testOpenChannelAndUseControls] — après « fermeture du lecteur (Retour) » : état 4, focus channel-101
Test Case '-[MinuitUITests.MinuitUITests testOpenChannelAndUseControls]' passed (30.104 seconds).
[MINUIT-UITEST] -[MinuitUITests testPreviewThenFullScreen] — focus dans la liste : channel-101
[MINUIT-UITEST] -[MinuitUITests testPreviewThenFullScreen] — après « aperçu vidéo dans la fiche » : état 4, focus channel-102
[MINUIT-UITEST] -[MinuitUITests testPreviewThenFullScreen] — après « passage en plein écran » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testPreviewThenFullScreen] — après « retour à la liste » : état 4, focus channel-102
Test Case '-[MinuitUITests.MinuitUITests testPreviewThenFullScreen]' passed (23.439 seconds).
[MINUIT-UITEST] -[MinuitUITests testReplayFromProgrammePanel] — focus dans la liste : channel-101
[MINUIT-UITEST] -[MinuitUITests testReplayFromProgrammePanel] — après « ouverture de la chaîne » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testReplayFromProgrammePanel] — panneau des programmes, focus «09:00, Grand Format, Depuis le début»
[MINUIT-UITEST] -[MinuitUITests testReplayFromProgrammePanel] — après « lancement d'un replay » : état 4, focus <aucun>
[MINUIT-UITEST] -[MinuitUITests testReplayFromProgrammePanel] — barre de transport : badge REPLAY true, focus «Pause»
Test Case '-[MinuitUITests.MinuitUITests testReplayFromProgrammePanel]' passed (31.581 seconds).
[MINUIT-UITEST] -[MinuitUITests testSeriesShelvesAndGrid] — menu des séries : vod-s77
/Users/builder/clone/App/UITests/MinuitUITests.swift:328: error: -[MinuitUITests.MinuitUITests testSeriesShelvesAndGrid] : XCTAssertTrue failed - le menu des séries doit être atteignable
Test Case '-[MinuitUITests.MinuitUITests testSeriesShelvesAndGrid]' failed (23.762 seconds).
[MINUIT-UITEST] -[MinuitUITests testTopBarStaysVisibleWithScrolledList] — focus dans la liste : channel-101
[MINUIT-UITEST] -[MinuitUITests testTopBarStaysVisibleWithScrolledList] — barre du haut : existe true, cadre (671.5, 74.5, 122.0, 42.5), focus channel-501
[MINUIT-UITEST] -[MinuitUITests testTopBarStaysVisibleWithScrolledList] — capsule de navigation, liste défilée : cadre (671.5, 74.5, 122.0, 42.5), écran (0.0, 0.0, 1920.0, 1080.0)
[MINUIT-UITEST] -[MinuitUITests testTopBarStaysVisibleWithScrolledList] — après 2 × Retour : focus nav-live
Test Case '-[MinuitUITests.MinuitUITests testTopBarStaysVisibleWithScrolledList]' passed (35.964 seconds).
** TEST EXECUTE FAILED **
--- fin du journal
    t =    35.51s Added attachment named '08-retour-menu'
    t =    35.52s Checking existence of `Any (Elements matching predicate 'hasFocus == 1')`
    t =    35.57s Find the Any (Elements matching predicate 'hasFocus == 1')
    t =    35.71s Find the "nav-live" Button
    t =    35.75s Tear Down
Test Case '-[MinuitUITests.MinuitUITests testTopBarStaysVisibleWithScrolledList]' passed (35.964 seconds).
Test Suite 'MinuitUITests' failed at 2026-12-28 09:19:09.409.
	 Executed 11 tests, with 1 failure (0 unexpected) in 304.745 (304.768) seconds
Test Suite 'MinuitUITests.xctest' failed at 2026-12-28 09:19:09.410.
	 Executed 11 tests, with 1 failure (0 unexpected) in 304.745 (304.770) seconds
Test Suite 'All tests' failed at 2026-12-28 09:19:09.411.
	 Executed 11 tests, with 1 failure (0 unexpected) in 304.745 (304.773) seconds
2026-12-28 09:19:09.761 xcodebuild[2395:17123] [MT] IDETestOperationsObserverDebug: 357.613 elapsed -- Testing started completed.
2026-12-28 09:19:09.761 xcodebuild[2395:17123] [MT] IDETestOperationsObserverDebug: 0.000 sec, +0.000 sec -- start
2026-12-28 09:19:09.761 xcodebuild[2395:17123] [MT] IDETestOperationsObserverDebug: 357.613 sec, +357.613 sec -- end

Test session results, code coverage, and logs:
	/Users/builder/clone/ui-tests.xcresult

Failing tests:
	MinuitUITests.testSeriesShelvesAndGrid()

** TEST EXECUTE FAILED **

Testing started
```
