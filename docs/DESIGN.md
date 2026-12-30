# Direction artistique « Éclipse »

Choisie sur maquettes le 30 décembre 2026, après l'abandon de « Première » (`design/premiere/`).
Référence : l'application Apple TV. Tout le système est dans `App/Sources/Theme/Theme.swift`.
Cotes en points d'un écran de 1920 × 1080.

## Principes

1. **Le direct est le décor.** Accueil, Chaînes et Guide montrent en grand la chaîne sélectionnée
   (`LiveBackdrop`), sans le son ; les textes se posent là où l'image s'efface.
2. **Blanc veut dire « ici ».** La surface sélectionnée devient blanche, son texte passe à l'encre,
   et elle se soulève un peu (boutons, cartes, affiches).
3. **L'or de l'éclipse veut dire « le temps ».** Progression, heure actuelle, heure du programme
   suivant ; et l'étoile des favoris dans le guide.
4. **Les absences sont dites** : « Programme non communiqué », logo ou nom de la chaîne sur sa
   couleur, titre écrit sur l'affiche manquante.

## Couleurs

| Rôle | Valeur |
|---|---|
| Fond | `#070A16`, éclairé par le haut (`AppBackground`) |
| Texte principal | blanc |
| Texte secondaire | blanc 66 % |
| Sélection | blanc, texte `#0B0E1C` |
| Temps | `#FFCF8F` |
| Bouton, carte et choix courant au repos | blanc 14 % |
| Séparateur | blanc 16 % |
| Chaîne ou titre sans image | `ChannelColor.palette`, stable par nom |

## Typographie

Geist (licence OFL, `App/Resources/Fonts`), jamais sous 24 points. `GeistTitre-Bold` est la graisse
650 du fichier variable, approche resserrée de 2,8 % dans le fichier : aucun réglage dans le code.

| Usage | Fichier | Taille |
|---|---|---|
| Titre de l'accueil | GeistTitre-Bold | 88 |
| Titre du guide, des chaînes | GeistTitre-Bold | 74, 68 |
| Titre de section | GeistTitre-Bold | 44 |
| Bouton | Geist-SemiBold | 32 (secondaire 26) |
| Listes, grille, résumés | Geist-Medium | 26 à 30 |
| Horaires, métadonnées | Geist-Medium, chiffres alignés | 27 |
| Mentions | Geist-Medium | 24 |

`TitleText` ne coupe jamais un mot : la taille baisse par paliers et le titre gagne des lignes dans
la même hauteur, avant troncature.

## Guide

En haut, la case sélectionnée en grand sur le direct de sa chaîne ; puis les groupes de chaînes et
« Maintenant », « Ce soir », « Demain soir » ; puis la frise et cinq lignes de 90, jusqu'au bord droit.
Une case montre titre et horaires, l'heure de début seule sous 210 points, rien sous 90. Les
programmes en cours sont plus clairs ; un trait doré marque l'heure actuelle. Aller à gauche ou à
droite du bord fait glisser la fenêtre de six heures.

## Logos

Posés sans cadre sur le fond. Un logo sombre d'une seule couleur est dessiné en blanc, à l'encre sur
une sélection ; un logo livré avec son fond le garde ; un logo sombre à plusieurs couleurs est posé
sur un fond blanc ; un logo clair reçoit un fond sombre quand sa ligne est sélectionnée.

## Icône, Top Shelf

`design/eclipse/dessin.py` dessine les images ; `python scripts/make_assets.py` les met aux tailles
de tvOS. Icône en deux calques : le ciel, puis l'éclipse, qui glisse devant (parallaxe du système).

## Choix particuliers

- **Films, Séries** : bouton « Catégories » ajouté à la première rangée (il remplace l'ancien
  menu latéral).
- **Lecteur du direct** : pas de bouton « Sous-titres » (la fonction n'existe pas en direct) ;
  « Chaînes », « Programmes », « Favori », « Image » et « Plus » en plus.
- **Réglages** : les rubriques réelles de l'application, pas les trois lignes de la maquette.
- **Système** : clavier, champ de recherche et menus d'appui long gardent le dessin de tvOS.
