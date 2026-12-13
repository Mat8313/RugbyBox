# 🏉 RugbyBox

**Un boîtier d'affichage tactile et autonome pour suivre le rugby : Top 14, coupes d'Europe, Six Nations, tests de la France… avec un club favori mis en avant (RC Toulon par défaut).**

On le branche, on choisit son Wi-Fi depuis un téléphone, et c'est tout. Prochain match du favori, matchs du jour en direct, classements et fiches d'équipe défilent sur un écran tactile de 5", sans clavier, sans souris et sans intervention.

> [!NOTE]
> ✅ **Le logiciel est fini et tourne sur le vrai boîtier** (v0.2.4, installée toute seule par la mise à jour automatique). Reste le boîtier imprimé en 3D, en cours d'impression. Voir la [feuille de route](#-feuille-de-route).

---

## Sommaire

- [Objectifs](#-objectifs)
- [Fonctionnalités](#-fonctionnalités)
- [Matériel](#-matériel)
- [Architecture](#-architecture)
- [Structure du dépôt](#-structure-du-dépôt)
- [Démarrage rapide](#-démarrage-rapide)
- [Déploiement et mises à jour](#-déploiement-et-mises-à-jour)
- [Qualité et tests](#-qualité-et-tests)
- [Feuille de route](#-feuille-de-route)
- [Conventions](#-conventions)
- [Avertissement](#-avertissement)

---

## 🎯 Objectifs

Ce boîtier est destiné à être **offert**. Il doit donc fonctionner seul pendant des mois.

| Principe | Concrètement |
|---|---|
| **Robuste** | Le dernier classement valide est gardé sur la carte SD et réaffiché si ESPN ne répond pas ; nouvel essai automatique ; jamais d'erreur brute à l'écran. |
| **Autonome** | Démarrage automatique, relance en cas de plantage (systemd), mise à jour chaque nuit avec retour arrière automatique. |
| **Simple à configurer** | Sans réseau connu, la box diffuse le Wi-Fi « RugbyBox » et affiche un QR code : on choisit son réseau depuis un téléphone. |
| **Durable** | Système en lecture seule (la box peut être débranchée n'importe quand), écran éteint la nuit. |

---

## ✨ Fonctionnalités

- **Favori** : prochain match (« Samedi 19 décembre · 14:30 / à LOU Rugby »), forme, place au classement. Au choix parmi les 14 clubs du Top 14.
- **Journée** : matchs du jour, ou de la prochaine journée à 14 jours, toutes compétitions suivies confondues, avec le score et la phase en direct (1re mi-temps, mi-temps, 2e mi-temps).
- **Multiplex** : pendant un créneau en direct, les matchs simultanés tournent ; un match qui marque passe en grand.
- **Page d'un match** : compositions, fil du match, forme des équipes, face-à-face.
- **Classements** : un par compétition suivie, avec rotation des poules et **classement provisoire en direct**.
- **Fiche d'équipe** : ouverte depuis le classement ou un match.
- **Réglages** (appui long n'importe où) : club favori, compétitions suivies, portrait / paysage, ordre et durée des pages du carrousel.
- Écran de démarrage, parcours de premier lancement, écran éteint de 1 h à 7 h (réveil au toucher ou pendant un match en direct).

Données : **ESPN** (API publique et gratuite, non officielle). 10 compétitions disponibles ; pas de Pro D2 chez ESPN.

---

## 🔧 Matériel

| Composant | Choix | Remarque |
|---|---|---|
| Carte | **Raspberry Pi 4, 1 Go** | Suffisant : l'app occupe environ 150 Mo, sans bureau graphique |
| Écran | **Raspberry Pi Touch Display 2, 5"** | 720×1280, portrait natif, tactile capacitif |
| Stockage | Carte microSD 64 Go | Système en lecture seule, données sur une partition à part |
| Alimentation | Officielle Raspberry Pi 15,3 W (USB-C) | Évite les chutes de tension |
| Refroidissement | Dissipateur passif 40×30×5 mm | 36 à 38 °C en marche, sans ventilateur |
| Boîtier | Imprimé en 3D (modèle paramétrique build123d) | Une seule béquille : tient debout en portrait et en paysage |

Coût du matériel : environ 110 €.

---

## 🏗 Architecture

### Vue d'ensemble

```mermaid
flowchart LR
    subgraph Pi["Raspberry Pi — Raspberry Pi OS Lite 64 bits (lecture seule)"]
        direction TB
        SD["systemd<br/>démarrage + relance auto"] --> FP["flutter-pi<br/>affichage direct DRM/KMS"]
        FP --> APP["App Flutter RugbyBox"]
        UPD["rugbybox-updater<br/>(timer systemd, chaque nuit)"] -.installe / revient en arrière.-> APP
        WIFI["comitup<br/>portail Wi-Fi"] -.état.-> APP
        DATA[("/data<br/>réglages, cache, versions")]
        APP --> DATA
    end
    APP -- HTTPS --> API[("ESPN<br/>scores et classements")]
    UPD -- HTTPS --> GH[("GitHub Releases")]
    CI["GitHub Actions<br/>tests + build ARM64"] --> GH
```

- **[flutter-pi](https://github.com/ardera/flutter-pi)** exécute Flutter directement sur l'écran, sans bureau graphique (ni X11 ni Wayland) : moins de mémoire, démarrage plus rapide.
- **systemd** lance l'application au démarrage et la relance si elle plante.
- **`rugbybox-updater`** (programme Dart séparé, dans [`updater/`](updater/)) vérifie chaque nuit les releases GitHub, contrôle le SHA-256, installe la version dans un nouveau dossier et bascule un lien symbolique. Si l'app n'écrit pas son signal de vie dans les 90 s, il revient à la version précédente et note la mauvaise version.
- **[comitup](https://github.com/davesteele/comitup)** gère le Wi-Fi : sans réseau connu, la box devient un point d'accès « RugbyBox ».
- **Lecture seule** : la racine est figée (`overlayroot`), les données vivent sur une partition `/data`.

### Architecture de l'application

Le code est organisé **par fonctionnalité** (*feature-first*). Chaque fonctionnalité est découpée en trois couches :

```
presentation  ──►  domain  ◄──  data
 (widgets,         (entités,     (ESPN, cache,
  état Riverpod)    règles)       conversion JSON)
```

- **`domain`** : du Dart pur, sans Flutter, HTTP ni JSON. Entités immuables ([Freezed](https://pub.dev/packages/freezed)), heures en UTC.
- **`data`** : DTO ESPN, *mappers* stricts (un match « fantôme » est rejeté et journalisé), *repository* avec cache par saison et repli sur la saison précédente.
- **`presentation`** : widgets et état avec **[Riverpod 3](https://riverpod.dev)** ; rafraîchissement adaptatif (30 s en direct, 5 min autour d'un coup d'envoi, 30 min sinon).

L'application est assemblée à **un seul endroit**, [`bootstrap()`](rugby_box/lib/app/bootstrap.dart). Trois points d'entrée l'appellent :

| Point d'entrée | Usage | Données |
|---|---|---|
| [`main.dart`](rugby_box/lib/main.dart) | Production (Raspberry Pi) | ESPN |
| [`main_desktop.dart`](rugby_box/lib/main_desktop.dart) | Développement (PC), simulateur d'écran | Fictives |
| [`main_desktop_api.dart`](rugby_box/lib/main_desktop_api.dart) | Développement (PC), simulateur d'écran | ESPN |

---

## 📁 Structure du dépôt

```
RugbyBox/
├── README.md
├── rugby_box/                  # Application Flutter
│   ├── lib/
│   │   ├── main*.dart          # Points d'entrée
│   │   ├── app/                # Assemblage, carrousel, écran de démarrage, veille
│   │   ├── core/               # Domaine, données ESPN, stockage, heure de Paris, UI commune
│   │   ├── features/           # favorite, fixtures, match, multiplex, standings,
│   │   │                       # team, settings, wifi, onboarding
│   │   └── dev/                # Simulateur d'écran (importé seulement par main_desktop*)
│   └── test/                   # Tests unitaires et widget, relevés ESPN réels
├── updater/                    # Programme de mise à jour OTA (Dart, compilé en ARM64)
├── deploy/                     # systemd, installation, déploiement depuis le PC, Wi-Fi
└── .github/workflows/          # Release : tests, build ARM64, publication
```

---

## 🚀 Démarrage rapide

### Prérequis

- [Flutter](https://docs.flutter.dev/get-started/install) **3.47+** (Dart 3.13+), canal stable
- Windows avec le support Flutter Desktop activé, ou Linux (WSL2 accepté)

### Lancer l'application sur PC

```bash
git clone https://github.com/Mat8313/RugbyBox.git
cd RugbyBox/rugby_box
flutter pub get

# Données fictives, écran simulé (bouton de rotation portrait / paysage)
flutter run -d windows -t lib/main_desktop.dart

# Vraies données ESPN
flutter run -d windows -t lib/main_desktop_api.dart

# Dans le navigateur
flutter run -d chrome -t lib/main_desktop.dart
```

> [!TIP]
> Sans `-t`, Flutter lance `lib/main.dart`, le point d'entrée de production. Sur le Pi, flutter-pi doit recevoir `--pixel-ratio 1.5` : le rendu est alors identique au simulateur.

---

## 📦 Déploiement et mises à jour

Tout est décrit dans [`deploy/README.md`](deploy/README.md). En résumé :

1. **Une fois**, sur le Pi : `sudo ./install.sh` (service, updater, comitup, synchro de l'heure, démarrage silencieux).
2. **En développement**, depuis le PC : `deploy/deploy.ps1` construit l'app, la copie dans `/opt/rugbybox/releases/<date-commit>`, bascule le lien `current` et relance (`-Rollback` pour revenir en arrière).
3. **En production** : pousser un tag `vX.Y.Z`. La CI ([`release.yml`](.github/workflows/release.yml)) lance les tests, construit l'archive ARM64 et son SHA-256, puis publie la release. Les box l'installent la nuit suivante.

---

## ✅ Qualité et tests

Depuis `rugby_box/` (et `updater/` avec `dart test`) :

```bash
dart format .       # Formatage
flutter analyze     # Analyse statique (mode strict)
flutter test        # Tests
```

- Environ **770 tests** (app + updater), dont des tests d'intégration sur des **relevés réels d'ESPN** capturés pendant un match en direct (Toulon – Vannes).
- Analyse stricte : `strict-casts`, `strict-inference`, `strict-raw-types`, plus [`flutter_lints`](https://pub.dev/packages/flutter_lints).
- **Tests de mutation** ([dart_mutant](https://pub.dev/packages/dart_mutant)) sur toute la logique : chaque mutant survivant est tué par un test, ou documenté comme équivalent.

**Ces trois commandes doivent réussir avant chaque commit.**

---

## 🗺 Feuille de route

- [x] **Phase 0 — Fondations** : squelette, `bootstrap()`, Riverpod, analyse stricte, choix de la source (ESPN)
- [x] **Phase 1 — Application** : domaine, données ESPN, cache, toutes les compétitions, écrans, journalisation
- [x] **Phase 2 — Intégration continue** : tests + build ARM64 + publication sur tag
- [x] **Phase 3 — Matériel** : Pi OS Lite, flutter-pi, Touch Display 2
- [x] **Phase 4 — Système** : service systemd, lecture seule, écran éteint la nuit
- [x] **Phase 5 — Wi-Fi** : portail comitup + QR code dans l'app
- [x] **Phase 6 — Mises à jour OTA** : GitHub Releases, SHA-256, retour arrière automatique
- [ ] **Phase 7 — Finitions**
  - [x] Modèle du boîtier 3D et fichiers d'impression
  - [ ] Impression et montage du boîtier
  - [ ] Limites mémoire du service (`MemoryHigh` / `MemoryMax`), zram à remettre
  - [ ] Visite guidée au premier démarrage

---

## 📐 Conventions

- **Branches** : `main` est toujours stable ; les développements se font sur des branches `feat/…`, `fix/…`, fusionnées en *fast-forward*.
- **Commits** : messages en français, courts, à l'impératif.
- **Code** : pas de logique métier dans les widgets ; objets du domaine immuables ; heures stockées en UTC, converties en heure de Paris à l'affichage.
- **Dépendances** : ajoutées au cas par cas, avec une justification. Aucun plugin réservé au bureau dans le code de production (flutter-pi).

---

## ⚖️ Avertissement

Projet personnel et non commercial. **Non affilié** à la Ligue Nationale de Rugby, à l'EPCR, à ESPN ni au Rugby Club Toulonnais. Les données viennent d'une API ESPN publique mais non officielle. Les noms, logos et marques cités appartiennent à leurs propriétaires respectifs ; les écussons ne sont pas inclus dans le dépôt.

Licence : *à définir.*
