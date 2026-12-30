# État de validation

Légende : ✅ fait · ⏳ à faire · — sans objet

| Fonctionnalité | 1. Implémentée | 2. Compilée | 3. Test automatisé | 4. Vérifiée sur Apple TV |
|---|---|---|---|---|
| Analyse de l'adresse serveur, URL Xtream (direct, timeshift ×2 styles) | ✅ | ✅ Linux | ✅ | ⏳ |
| Authentification, états de compte (actif, expiré, banni, refus) | ✅ | ✅ | ✅ | ✅ connexion (serveur HTTP) |
| Décodage tolérant (types variables, entrées invalides, doublons, VOD égarée) | ✅ | ✅ Linux | ✅ | ⏳ |
| Nouvelles tentatives bornées, erreurs sans secret | ✅ | ✅ Linux | ✅ | — |
| Masquage des secrets dans les journaux | ✅ | ✅ Linux | ✅ | — |
| EPG Xtream (base64, horodatages, forme objet) | ✅ | ✅ Linux | ✅ | ⏳ |
| XMLTV (flux, filtres, multilingue, fichier tronqué, liaison par nom) | ✅ | ✅ Linux | ✅ | ⏳ |
| Index EPG, fusion, nettoyage, trous, cache | ✅ | ✅ Linux | ✅ | ⏳ |
| Fuseaux horaires et changements d'heure | ✅ | ✅ Linux | ✅ | ⏳ |
| Catalogue, recherche, catégories masquées/réordonnées, adultes | ✅ | ✅ Linux | ✅ | ⏳ |
| Repli du catalogue par catégorie si la liste complète est refusée | ✅ | ✅ | ✅ | ⏳ |
| Page d'erreur du fournisseur reconnue à l'abandon d'une chaîne (sondage 4 Ko) | ✅ | ✅ | ✅ (classement) | ⏳ |
| Favoris, récentes, dernière chaîne (persistance) | ✅ | ✅ Linux | ✅ | ⏳ |
| Zapping (boucle, rappel, regroupement des appuis) | ✅ | ✅ Linux | ✅ (logique) | ⏳ |
| Planification moteur × format, mémoire par chaîne | ✅ | ✅ Linux | ✅ | ⏳ |
| Détection image figée / son sans image / blocage | ✅ | ✅ Linux | ✅ (scénarios) | ⏳ |
| Échelle de reprise bornée | ✅ | ✅ Linux | ✅ | ⏳ |
| Disponibilité replay / Start Over, sondage d'archive | ✅ | ✅ Linux | ✅ | ⏳ |
| Replay : connexion libérée avant le sondage, sans Range, seconde passe, autre style d'URL | ✅ | ✅ (build 101) | ✅ (sondage) | ⏳ |
| Replay : archive redirigée vers un serveur injoignable au sondage, lecture tentée quand même | ✅ | ✅ (build 102) | ✅ (verdict) | ⏳ |
| Redirection `https://…:8080` (port HTTP) ramenée en HTTP : sondages, archives, films | ✅ | ✅ (build 103) | ✅ | ⏳ |
| Direct : redirection cassée réparée après un refus TLS ; un nouvel essai après un 407 (compte à une connexion) | ✅ | ✅ (build 104) | ✅ (407) | ⏳ |
| Direct : après un refus TLS, reprise depuis le MPEG-TS sur l'adresse réparée ; réparation d'emblée une fois vue | ✅ | ✅ (build 105) | ✅ | ⏳ |
| Direct comme le lecteur web : agent VLC par défaut, redirection réparée dès le premier chargement, 0,5 s entre deux flux | ✅ | ✅ (build 106) | ✅ (réglage par défaut) | ⏳ |
| Relais local des flux (127.0.0.1) : direct, replay, films ; redirections réparées à chaque saut, HLS réécrit, séance précédente coupée + 0,5 s ; réglage pour le désactiver | ✅ | ✅ (build 107) | ✅ (routes, réécriture HLS, en-têtes) | ❌ même échec (build 107) |
| Relais en TCP brut (framework Network), sans URLSession : `.dad` est dans la liste HSTS préchargée, CFNetwork forçait HTTPS sur `….dad:8080` ; 407/456/458 réessayé après 4 s | ✅ | ✅ (build 108) | ✅ (requête, en-tête, chunked) | ⏳ |
| Essai (branche `essai`, hors `main`) : accueil « direct en plein écran », menu natif de tvOS, films et séries regroupés dans un onglet | ✅ | ✅ simulateur | ✅ simulateur (12 tests d'interface, captures relues) | ⏳ |
| Essai (branche `essai`, hors `main`) : direction « Éclipse » : icône, Geist, sélection blanche, guide et chaînes sur le direct (voir `DESIGN.md`) | ✅ | ✅ simulateur | ✅ simulateur (12 tests d'interface, captures relues) | ⏳ |
| Interface v4 « Première » : emblème « Le Seuil », Manrope, sélection vermillon ; tous les écrans refaits | ✅ | ✅ simulateur | ✅ simulateur (12 tests d'interface, captures relues) | ⏳ |
| Guide : la fenêtre horaire glisse au bord sans déplacer la case choisie (avant : saut de 6 heures) | ✅ | ✅ simulateur | ✅ simulateur | ⏳ |
| Lecteur : la sélection ne revient plus sur « Pause » quand l'état du flux change | ✅ | ✅ simulateur | ✅ simulateur | ⏳ |
| (remplacée) Interface v3 « Affiche » : image du titre focalisé en plein écran (accueil, films, séries), chaînes sans cadre, menu à icônes, guide, fiches et lecteur accordés | ✅ | ✅ simulateur | ✅ simulateur (navigation, 11 tests ; captures relues) | ⏳ |
| Guide : image d'un programme conservée quand le guide détaillé complète le XMLTV | ✅ | ✅ | ✅ | ⏳ |
| Replay comme le lecteur web : sans sondage, URL `/timeshift/…/<id>.ts` lue directement par le relais, fuseau mesuré sur l'horloge du serveur, `has_archive` ignoré, « reprendre au début » jusqu'à maintenant puis retour au direct | ✅ | ✅ (build 109) | ✅ (fuseau, disponibilité) | ⏳ |
| Keychain, reconnexion automatique, mode dégradé | ✅ | ✅ | ⏳ | ⏳ |
| Moteur AVPlayer (HLS) | ✅ | ✅ | ⏳ | ⏳ |
| Moteur AetherEngine (TS, HLS, archives) | ✅ | ✅ | ⏳ | ⏳ |
| Contrôleur de lecture (génération, un seul moteur, veille, réseau) | ✅ | ✅ | ⏳ | ⏳ |
| Lecteur : télécommande, bandeau, commandes, panneaux, transport replay | ✅ | ✅ | ✅ simulateur (ouverture, commandes, zapping, Retour) | ✅ lecture HD/FHD, zapping, panneaux |
| Guide TV (grille virtualisée, ligne maintenant, fenêtre glissante) | ✅ | ✅ | ⏳ | ⏳ |
| Interface v2 « verre » : barre du haut, écran Direct, recherche, réglages | ✅ | ✅ | ✅ simulateur (mode démo) | ✅ barre du haut, lecture, zapping (build 10) |
| Bandeau : retard sur le direct après une pause, Retour pour rattraper | ✅ | ✅ | ✅ (calcul du retard) | ⏳ |
| Aide de la télécommande (lecteur, écran Direct) | ✅ | ✅ | — | ⏳ |
| Diagnostic réseau local / Internet / fournisseur (panneau Informations, écran d'échec) | ✅ | ✅ | ✅ (conclusion) | ⏳ |
| Versions d'une chaîne regroupées (HD/FHD/4K), choix et repli automatique | ✅ | ✅ | ✅ (regroupement) | ⏳ |
| Lecteur : barre position / direct après une pause | ✅ | ✅ | — | ⏳ |
| Guide : fiche du programme focalisé en tête | ✅ | ✅ | — | ⏳ |
| Configuration par téléphone (QR code, serveur local, code à 6 chiffres) | ✅ | ✅ | ✅ (code, requêtes) | ⏳ |
| Lien M3U converti en compte Xtream (connexion, page du téléphone) | ✅ | ✅ | ✅ | ⏳ |
| Reconnexion d'AetherEngine respectée (délai de grâce, message « Reconnexion au fournisseur ») | ✅ | ✅ | ✅ | ⏳ |
| Qualité automatique : descend après arrêts répétés, remonte après 15 min stables | ✅ | ✅ | ✅ (politique) | ⏳ |
| Accueil « À l'antenne » en rangées : vos chaînes, thèmes, marques | ✅ | ✅ | ✅ (marques) | ⏳ |
| Guide : groupes de chaînes (Favoris, Toutes, Récentes, catégories), légende, grille resserrée | ✅ | ✅ | — | ⏳ |
| Guide : colonne des chaînes réduite au numéro et au logo (nom dans la fiche) | ✅ | ✅ | — | ⏳ |
| Guide XMLTV supplémentaire (adresse, .xml.gz), complète les chaînes non couvertes | ✅ | ✅ | ✅ (gzip) | ⏳ |
| Noms de chaînes simplifiés (sans préfixe ni qualité), réglable | ✅ | ✅ | ✅ | ⏳ |
| Aperçu vidéo muet dans la fiche du guide, réglable | ✅ | ✅ | — | ⏳ |
| Icône et Top Shelf | ✅ | ✅ | — | ⏳ |
| Relais local : écoute recréée après la mise en veille, liée à 127.0.0.1 (build 109 : -1004) | ✅ | ✅ (build 110) | — | ⏳ |
| Films et séries : client VOD Xtream, décodage tolérant, URL de lecture, repli par catégorie | ✅ | ✅ | ✅ | ⏳ |
| Films et séries : onglets (grille, catégories, ajouts récents), fiches, recherche | ✅ | ✅ | ✅ simulateur (grille, fiche) | ⏳ |
| Films et séries : reprise, vus, « Continuer à regarder », « À suivre » | ✅ | ✅ | ✅ (progression) | ⏳ |
| Lecteur VOD : AetherEngine puis AVPlayer, ±10 s, avance rapide, pistes, épisode suivant | ✅ | ✅ | ✅ simulateur (ouverture, pistes, Retour) | ⏳ |

État au 28 décembre 2026 :
- **132 tests du cœur et 12 tests d'interface réussis** (28 décembre 2026, Codemagic) ; vérifications statiques OK.
- **Depuis le 14 novembre 2026, CI sur Codemagic** (compte GitHub bloqué pour facturation) :
  Mac mini M2, Xcode 27.1, Release `build-1NN` (build 101 : correctif du replay). Les tests
  d'interface ne sont pas lancés à chaque version : un push sur la branche `captures` les lance
  sur simulateur et publie les captures (workflow `captures`, aucune Release).
- **Application tvOS compilée** par la CI (image `xcode-27`, Xcode 27.1), sans avertissement
  dans le code de Minuit ; IPA vérifiée (arm64, tvOS, frameworks FFmpeg) — Release `build-3`.
- **Apple TV (retour utilisateur)** : installation via atvloadly OK, connexion à un serveur
  Xtream en HTTP OK, application jugée « déjà très fonctionnelle ». Les fonctions sont à
  qualifier une par une (lecture, zapping, guide, replay…).

### Tests d'interface (CI, simulateur tvOS 27.1, mode démo `-uitest`)

Lancement sur le menu (position réelle à l'écran vérifiée), ouverture d'une chaîne,
commandes du lecteur, zapping, Retour (liste → catégories → menu), liste défilée.
Les captures sont publiées sur la branche `ci-screenshots`. Le simulateur lit une vidéo
locale : il ne prouve rien sur les flux réels du fournisseur. Cette vidéo est muette : sur les
Mac de Codemagic, le rendu audio du système ne répond pas et bloquait le fil principal
(`AudioOutput.diagRendererState`, chemin logiciel d'AetherEngine) ; le son n'est donc pas
couvert par ces tests.

### Retours Apple TV (tvOS 27.2)

- Replay (build 110) : ne fonctionne toujours pas ; abandonné à la demande de l'utilisateur
  (« tant pis »). Les étiquettes « Replay » sont retirées des listes ; les boutons restent dans
  la fiche d'un programme et le panneau du lecteur.
- Lecture HD / Full HD OK ; 4K non (probablement côté fournisseur, à confirmer).
- Zapping fluide ; panneaux ◀ ▶ OK ; guide OK ; veille, réseau : OK.
- Replay (build 33) : toutes les archives « réponse vide ». Cause probable : sondage fait
  pendant que le direct ou l'aperçu du guide occupait la connexion du compte. Corrigé en
  build 101 (flux arrêté avant le sondage). Build 101 : redirection 302 vers des serveurs
  HTTPS (port 8080) où le sondage échoue sans réponse ; build 102 : lecture tentée quand même,
  erreur de connexion exacte journalisée. Build 102 : « certificat refusé » (-1200) ; vérifié
  depuis un PC : le port 8080 de ces serveurs ne parle que HTTP. Build 103 : cible ramenée en
  HTTP avant la lecture. À vérifier.
- Replay (build 26) : sondage OK et première image reçue, mais rien à l'écran. Cause probable
  corrigée en build 27 : le lecteur s'ouvrait pendant la fermeture de la fiche du guide (feuille),
  présentation ignorée par tvOS. Repère « Lecteur affiché » ajouté au journal. À vérifier.
- Build 10 : barre du haut visible (corrigé : le fond agrandissait la mise en page).

## Limites connues et incertitudes

- HSTS : URLSession et AVPlayer réécrivent tout `http://*.dad` en HTTPS (TLD préchargé).
  Seul le relais (TCP brut) lit ces serveurs ; relais désactivé, ces chaînes échouent, et les
  sondages d'archive (URLSession) peuvent échouer sur ces redirections.

- Chemin logiciel d'AetherEngine (codecs non pris en charge par le matériel) : pas
  de signal vidéo indépendant de l'horloge ; la détection d'image figée y repose sur
  la première image et l'horloge.
- AVPlayer (repli) applique les critères d'affichage après chargement : une variante
  HDR peut être refusée si l'écran n'est pas déjà en HDR (comportement tvOS 26.5+).
- Archives MPEG-TS : repositionnement par nouvelle requête, précision d'une minute.
- Start Over d'un programme en cours : dépend de l'enregistrement côté fournisseur,
  confirmé par sondage seulement.
- Comportement de la télécommande sans élément focalisable (appuis reçus par le
  contrôleur du lecteur) : conforme aux pratiques courantes, à vérifier sur l'appareil.
- Films et séries : en simulateur, après fermeture d'une fiche, aucun élément n'a le focus
  (un appui sur une flèche le rend) ; à vérifier sur l'Apple TV. Lecture des MKV/HEVC et
  sous-titres intégrés : non vérifiés sur des fichiers réels du fournisseur.
- Débit, temps de zapping, 4K/HDR, Atmos : non mesurés tant que l'application n'a pas
  tourné sur votre Apple TV avec votre fournisseur.
