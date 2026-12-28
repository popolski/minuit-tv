# Direction artistique « Première »

Validée sur maquettes en décembre 2026. Source : `design/premiere/` (fichiers fournis, jamais
redessinés, et `guide-visuel.md`). Tout le système est dans `App/Sources/Theme/Theme.swift`.
Cotes en points d'un écran de 1920 × 1080.

## Principes

1. **L'image d'abord.** Jamais assombrie, angles droits, pas de texte posé dessus.
2. **Le vermillon veut dire « ici ».** Il ne sert qu'à la sélection (et à l'emblème). Direct,
   progression, erreurs : ivoire.
3. **La sélection change la surface, rien d'autre.** Pas d'agrandissement, de halo, d'ombre, de
   déplacement, ni d'assombrissement des voisins.
4. **Les absences sont dites** : « Programme non communiqué », logo ou nom de la chaîne sur sa
   couleur, titre écrit sur l'affiche manquante.

## Couleurs

| Rôle | Valeur |
|---|---|
| Fond (grain `Fond`, plein cadre) | `#0E090A` |
| Texte principal | `#FFF3DE` |
| Texte secondaire | `#CBBFB2` |
| Sélection | `#FF3915`, texte blanc |
| Bouton et case au repos | `#302A28` |
| Séparateur | `#514842` |
| Chaîne ou titre sans image | `ChannelColor.palette`, stable par nom |

## Typographie

Manrope (licence OFL, `App/Resources/Fonts`), jamais sous 24 points.

| Usage | Graisse | Taille / interligne |
|---|---|---|
| Titre de l'accueil et des fiches | 800 | 104 / 108 |
| Titre de page | 800 | 64 / 72 |
| Titre de section | 800 | 48 / 56 |
| Bouton | 700 | 36 |
| Menu, listes, grille, résumés | 600 | 32 / 42 |
| Horaires, métadonnées | 500 | 28 / 36 |
| Mentions | 600 | 24 / 32 |

`TitleText` ne coupe jamais un mot : la taille baisse par paliers et le titre gagne des lignes dans
la même hauteur, avant troncature.

## Mesures

Marges 80 (côtés) et 60 (haut, bas) ; bandeau supérieur 140. Boutons 88 (secondaires 64),
rayon 20 ; lignes 104, rayon 16 ; cases du guide 80, rayon 12 ; affiches 238 × 354 par sept ;
cartes 428 × 215 par quatre.

## Sélection

| Élément | Repos | Sélectionné |
|---|---|---|
| Bouton (`ActionButtonStyle`), case du guide | anthracite | vermillon, blanc 700 |
| Ligne, menu, catégorie, réglage (`RowButtonStyle`) | transparent | toute la surface vermillon |
| Affiche, carte (`selectionFrame`) | image seule | cadre intérieur de 6 et bandeau de 64 avec le titre |

Le choix courant (catégorie, groupe, saison) reste en ivoire et en gras quand la sélection est
ailleurs (`ChoiceLabel`).

## Logos

Posés sans cadre sur le fond. Un logo sombre d'une seule couleur est dessiné en ivoire ; un logo
livré avec son fond le garde, et ce fond devient celui de la carte sans image ; un logo sombre à plusieurs couleurs est posé sur un ivoire.

## Icône, Top Shelf

`python scripts/make_assets.py` met les fichiers de `design/premiere/` aux tailles de tvOS.
Le velours rouge n'apparaît que sur la bannière.

## Écarts assumés avec les maquettes

- **Guide** : sept lignes au lieu de huit, pour garder les groupes de chaînes, « Plus tôt /
  Maintenant / Plus tard », la ligne d'information et l'aperçu vidéo.
- **Films, Séries** : bouton « Catégories » ajouté à la première rangée (il remplace l'ancien
  menu latéral).
- **Lecteur du direct** : pas de bouton « Sous-titres » (la fonction n'existe pas en direct) ;
  « Chaînes », « Programmes », « Favori », « Image » et « Plus » en plus.
- **Réglages** : les rubriques réelles de l'application, pas les trois lignes de la maquette.
- **Système** : clavier, champ de recherche et menus d'appui long gardent le dessin de tvOS.
