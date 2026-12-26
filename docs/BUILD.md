# Compilation, coûts et installation

## Ce qui est possible (et ce qui ne l'est pas)

- **Compiler une application tvOS exige Xcode, donc macOS.** C'est impossible sous
  Windows et sur le NAS, y compris en Docker (le SDK tvOS n'existe pas pour Linux).
- **Le cœur métier (`MinuitCore`) compile et se teste sous Linux** : Docker sur le
  NAS DS224+ (x86_64) ou Docker Desktop sur Windows. Gratuit et illimité.
- La compilation tvOS se fait donc sur un **runner macOS GitHub Actions**, uniquement
  à la demande.

## Coûts vérifiés (documentation GitHub, novembre 2026)

| Élément | Valeur |
|---|---|
| Runners standard (y compris macOS) en **dépôt public** | **Gratuits** |
| Offre gratuite, dépôt privé : usage inclus | **12 $ / mois** |
| Runner Linux 2 cœurs | 0,006 $/min |
| Runner macOS (M1, 3 cœurs) | **0,062 $/min** → ≈ 190 min macOS incluses/mois |
| Sans moyen de paiement enregistré | usage **bloqué** une fois le quota atteint (aucune facture possible) |
| Stockage d'artefacts inclus (offre gratuite) | 500 Mo |

Estimation : un build tvOS ≈ 8 à 15 min (le premier plus long : téléchargement de
FFmpeg), soit ≈ 0,50 à 0,95 $ en dépôt privé : **12 à 20 builds/mois dans le quota
gratuit**, 0 $ en dépôt public.

## Stratégie retenue (même méthode que Lanterne)

Un seul workflow, `.github/workflows/build.yml`, déclenché à chaque `push` (branches
`main` et `claude/**`, tags `v*`), sur pull request ou à la main :

| Tâche | Runner | Rôle |
|---|---|---|
| `core-tests` | Linux | 84 tests du cœur + vérifications statiques |
| `app` | macOS `xcode-27` (Xcode 27.1) | compilation tvOS, IPA non signée, vérification de l'IPA (`scripts/verify-ipa.sh`) |
| `release` | Linux | sur `main` uniquement : publication de l'IPA dans une **Release GitHub** `build-N` |

Le dépôt étant public, ces runners sont gratuits. Économies conservées : annulation
du build précédent sur la même branche, cache des paquets Swift.

## Codemagic (depuis le 14 novembre 2026)

Le compte GitHub étant bloqué pour un problème de facturation, les builds passent par
**Codemagic** (`codemagic.yaml`), comme pour Aurora : Mac mini M2, Xcode 27.1, offre
gratuite de 500 minutes macOS par mois. Chaque push sur `main` lance tests du cœur,
vérifications statiques, IPA vérifiée et Release GitHub `build-NNN` (numéro Codemagic + 100).
Les tests d'interface sur simulateur ne sont pas lancés à chaque version (minutes comptées) :
pousser sur la branche `captures` les lance et publie les captures sur `ci-screenshots`.

Mise en place, une fois :
1. Dans Codemagic, ajouter l'application `popolski/minuit-tv` (même compte qu'Aurora).
2. Dans ses variables d'environnement, créer le groupe `github` avec `GITHUB_TOKEN`
   (secret) : jeton GitHub à grain fin donnant accès à `popolski/minuit-tv`,
   permission « Contents : Read and write ». Le jeton d'Aurora peut être modifié pour
   inclure aussi ce dépôt. Un jeton expiré arrête le build dès la première étape
   (`scripts/check-github-token.sh`) : en créer un nouveau et remplacer la valeur.
3. Activer le déclenchement par webhook sur `main`.

## Lancer les tests localement

NAS (SSH) ou Linux :

```bash
sh scripts/test-core.sh
```

Windows (PowerShell, Docker Desktop), depuis le dossier du dépôt :

```bash
powershell -ExecutionPolicy Bypass -File scripts/test-core.ps1
```

## Installer avec atvloadly

1. Télécharger le dernier IPA depuis les
   [Releases](https://github.com/popolski/minuit-tv/releases) (`build-N`, fichier
   `Minuit-…-unsigned.ipa`). Aucun compte GitHub nécessaire, pas de zip à extraire.
2. Dans l'interface web d'atvloadly (sur le NAS), choisir l'Apple TV appairée,
   importer l'IPA et se connecter avec l'identifiant Apple (un compte gratuit suffit).
3. atvloadly re-signe l'application (et peut modifier l'identifiant de bundle :
   l'application n'en dépend pas — pas de groupe Keychain, pas d'App Group).
4. Compte Apple gratuit : renouvellement tous les 7 jours (automatisé par atvloadly).
5. **Mise à jour** : ouvrir d'abord une autre app sur l'Apple TV, puis installer par-dessus
   (identifiants, favoris et réglages sont conservés).

Points d'attention :

- L'IPA embarque les frameworks dynamiques d'AetherEngine/FFmpeg ; atvloadly doit
  les re-signer (comportement standard de Sideloader). À confirmer au premier essai.
- Aucune capacité nécessitant un compte payant n'est utilisée (pas d'iCloud, pas de
  notifications).
