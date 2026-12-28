> Référence actuelle : [Première et Le Seuil](PREMIERE.md). Les notes ci-dessous décrivent la version historique.

# Direction artistique « Minuit »

> **Version 3 (« Affiche »)**, choisie sur maquettes en décembre 2026 : l'image du programme
> ou du film focalisé devient le décor de l'écran. Elle remplace la version « verre »
> (cadres gris translucides), jugée trop uniforme. Les versions précédentes sont résumées
> ensuite ; les principes et la palette restent valables.

## Version 3 « Affiche »

Cotes sur un écran de 1920 × 1080 points ; l'application occupe tout l'écran et chaque écran
pose ses marges.

- **Barre du haut** : emblème, navigation centrée sans capsule, heure. Le compte et le numéro
  de version sont dans Réglages ; seule une expiration à moins de 15 jours s'affiche ici.
- **Menu de gauche** (`RailMenu`) : icônes rondes de 64 pt, noms dépliés par-dessus le contenu
  quand il a le focus. Le contenu commence à 168 pt et ne bouge jamais.
- **Affiche** (`HeroStage`, `HeroArtworkView`) : image calée en haut à droite à la racine de
  l'application, fondue dans la nuit à gauche (titre) et en bas (rangées). Image large de
  préférence, sinon affiche verticale à droite, sinon logo de la chaîne sur sa couleur.
  Chargée seulement quand le focus s'arrête.
- **Accueil, Films, Séries** : titre de 92 pt sur deux lignes au plus, horaires ou année et
  durée, résumé de deux lignes, puis des rangées d'images. Films et séries : une rangée par
  catégorie ; la catégorie choisie dans le menu s'ouvre en grille.
- **Chaînes** : le programme d'abord (serif), « Chaîne · FHD » dessous, avancement à droite,
  aucun cadre au repos ; grand aperçu 16:9 et titre de 62 pt à droite.
- **Focus** : une image grandit (× 1,07), cerclée de clair, avec un halo à la couleur de la
  chaîne, et son texte reste clair (`ArtworkButtonStyle`, `artworkFocus`) ; une ligne ou un
  bouton s'inverse en pastille claire (`PlainRowButtonStyle`, `GlassRowButtonStyle`).
- **Titre sur une affiche de film** : seulement si l'image manque (les vraies affiches portent
  déjà leur titre).
- **Retiré des listes** : étiquettes « Replay », pastilles HD répétées, aides permanentes.

Les images viennent du fournisseur : guide XMLTV pour les programmes, fiches pour les films.

## Versions précédentes

> **Version 2 (verre)** — inspirée de l'esprit de Chillio (retour utilisateur), sans en copier
> l'identité : fond bleu nuit à halo coloré qui suit la chaîne focalisée, surfaces de verre
> translucides, **focus inversé** (pastille claire, texte nuit), capsule de navigation flottante
> (Recherche · Direct · Guide · Réglages), écran Direct en deux volets (catégories / chaînes),
> tuiles de logo à la couleur du logo, lecteur épuré (chaîne en haut à gauche, DIRECT en haut
> à droite, boutons ronds et menu flottant en bas à droite), réglages avec panneau d'identité.
> La version 1 est décrite ci-dessous ; palette et typographie restent valables.

## Intention

La télévision du soir : une pièce sombre, un écran qui ne crie pas. L'interface
s'efface devant l'image et ne se montre que pour répondre. Trois lumières seulement :

| Rôle | Couleur | Usage |
|---|---|---|
| Nuit | `#070B16` → `#0B1426` | Fonds, voiles au-dessus de la vidéo |
| Surface | `#111C33` / focus `#18264A` | Cartes, cases du guide |
| **Lune** | `#8FB8FF` | Focus, sélection, favoris |
| **Braise** | `#FF8A5B` | Direct, ligne « maintenant », progression |
| Archive | `#B49CFF` | Replay, Start Over |

Textes : `#EEF2FA` (principal), `#9AA8C7` (secondaire), `#5F6E8F` (tertiaire).

## Typographie

- **Titres de programmes en serif (New York)** : lecture éditoriale, comme un
  programme imprimé ; c'est la signature visuelle de l'application.
- Interface, chaînes et réglages en **SF Pro**.
- Horaires en **chiffres tabulaires** (alignés dans le guide et les bandeaux).
- Tailles pensées pour 3 m de distance : titres 34–56 pt, corps 24–28 pt, jamais sous 18 pt.

## Principes

1. **Le focus est une lumière, pas un effet.** Liseré lunaire, légère élévation
   (×1,04), ombre douce. Pas de parallaxe ni de rotation.
2. **La braise signifie « maintenant ».** Pastille DIRECT, ligne verticale du guide,
   barres de progression : un seul code couleur pour le temps réel.
3. **Panneaux latéraux plutôt que fenêtres.** Chaînes à gauche (◀), programmes à
   droite (▶), transport en bas : la direction du geste annonce le contenu.
4. **Voiles, pas de cadres.** Les informations sur la vidéo reposent sur des dégradés
   nuit, jamais sur des boîtes opaques.
5. **Mouvement discret** : 0,18 s pour le focus, ressort amorti pour les panneaux.
6. **Les absences sont dites.** « Programme non communiqué », « Replay expiré »,
   « Non archivé par le fournisseur » : jamais de case vide ni de bouton qui ne mène à rien.

## Icône

Croissant de lune (Lune) et symbole « lecture » braise sur un ciel nuit avec halo diffus.
Icône tvOS à deux couches (parallaxe système) et Top Shelf générées par
`scripts/make_assets.py` ; même dessin dans l'application (`MinuitMark`).
Variantes étudiées : `docs/icon-concepts/planche-croissant.png` (croissant) et
`docs/icon-concepts/planche.png` (autres pistes).

## Écrans

- **Accueil** : grande carte « Reprendre » (chaîne, programme, progression), rangées
  Favoris et Récentes.
- **Guide TV** : grille chaînes × temps, ligne braise, cases replay marquées, navigation
  Plus tôt / Maintenant / Plus tard, glissement automatique aux bords.
- **Chaînes** : catégories à gauche, chaînes à droite avec programme en cours, recherche.
- **Favoris** : grille, réorganisation par appui long.
- **Lecteur** : image seule par défaut ; bandeau au clic ; panneaux latéraux.
- **Réglages** : compte, lecture, catégories, guide, replay, réseau, diagnostics.
