<div align="center">
  <img src="assets/icon/icon.jpeg" alt="Logo Fonte" width="96" />
  <h1>Fonte</h1>
  <p><strong>Carnet d'entraînement de force 100 % local, hors ligne et sans suivi.</strong></p>
  <p>Conçu avec Flutter, Riverpod et SQLite (Drift) pour une saisie rapide en salle et un contrôle total de vos données.</p>
</div>

---

> [!IMPORTANT]
> **Confidentialité par conception :** Fonte n'effectue aucune requête réseau, n'inclut aucun compte utilisateur, aucune télémétrie, aucune publicité et aucun achat intégré. La version release Android supprime explicitement `INTERNET` et `ACCESS_NETWORK_STATE` lors de la fusion des manifestes (`android/app/src/release/AndroidManifest.xml`).

## Fonctionnalités

- **Routines & accueil** : bilan hebdomadaire, création, édition, réordonnancement et supersets.
- **Séance active résiliente** : persistance SQLite immédiate à chaque série ajoutée, modifiée ou cochée, reprise transparente après arrêt par l'OS, minuteur de repos avec notifications locales et maintien d'écran actif (`wakelock_plus`).
- **Calculateur de disques & records (PR)** : répartition et arrondi automatique des disques selon la barre et l'inventaire disponibles, détection automatique des records personnels et calcul du 1RM estimé (Epley / Brzycki).
- **Catalogue d'exercices local** : 120 exercices pré-chargés en français (6 groupes musculaires : Pectoraux, Dos, Jambes, Épaules, Bras, Abdos ; matériel : Barre, Haltères, Machine, Poids du corps), recherche instantanée, filtres et création d'exercices personnalisés.
- **Progrès (`Force | Muscles | Corps`)** :
  - **Force** : synthèse sur 30 jours, courbe de progression du 1RM estimé par exercice (`7J`, `30J`, `3M`, `Tout`) et records récents.
  - **Muscles** : répartition des séries effectives sur 7 jours.
  - **Corps** : suivi local du poids corporel, du taux de masse grasse et des notes/mensurations avec courbe de tendance.
- **Profil, calendrier & migration** : calendrier mensuel, préférences d'entraînement, import CSV (`Strong`, `Hevy`, format standard), export et restauration locale en `.json` / `.csv`.

## Design & ergonomie

- **Mode sombre natif exclusif** défini dans [DESIGN.md](DESIGN.md) (surface `#0E1012`, cartes `#181B20`, bordures `1 dp #272B33`, accent `#FF5A1F`).
- **Typographie embarquée localement** dans `assets/fonts/` : `Space Grotesk`, `Inter` et `JetBrains Mono` (avec chiffres tabulaires `FontFeature.tabularFigures()`).
- **Cibles tactiles** d'au moins `48×48 dp` pour les commandes utilisées en salle et mise en page responsive sans dimensions figées.

## Architecture

Le code suit une **Clean Architecture par module (feature-first)** :

```text
lib/
├── app/                          # Navigation GoRouter et coquille 4 onglets
├── core/
│   ├── database/                 # Schéma Drift/SQLite, enums et seed des 120 exercices
│   ├── math/                     # Calculs purs (1RM Epley/Brzycki, conversions, volume)
│   ├── services/                 # Notifications de repos, wakelock, préférences
│   ├── theme/                    # Tokens DESIGN.md (couleurs, typo, espacements)
│   └── utils/                    # Formatage français (kg/lb, virgule décimale, espaces insécables)
└── features/
    ├── active_workout/           # Séance en cours, calculateur de disques, détection PR
    ├── analytics/                # Onglet Progrès (Force, Muscles, Corps)
    ├── backup_migration/         # Profil, calendrier mensuel, import CSV, export/restauration
    ├── exercises/                # Catalogue local et création d'exercices personnalisés
    └── routines/                 # Accueil hebdomadaire et éditeur de routines
```

> [!NOTE]
> Le dossier `docs/stitch/` contient uniquement les exports de maquettes de référence. Il est strictement exclu de `pubspec.yaml` et n'est jamais importé par le code Dart.

## Prérequis

- **Flutter SDK** compatible avec Dart `^3.14.3`
- **Android SDK** (pour les builds/tests Android) ou **Xcode** sur macOS (pour iOS)

## Démarrage rapide

```bash
# Installer les dépendances
flutter pub get

# (Si vous modifiez le schéma Drift) Régénérer app_database.g.dart
dart run build_runner build --delete-conflicting-outputs

# Lancer l'application sur un appareil ou émulateur
flutter run
```

## Qualité & tests

```bash
# Analyse statique
flutter analyze --no-pub

# Suite complète de tests (math, base Drift, thème, widgets et parcours E2E)
flutter test --no-pub
```

Les calculs mathématiques critiques (1RM, répartition des disques, tonnage, séries effectives, détection des PR) sont isolés dans des classes Dart pures couvertes par des tests unitaires.

## Builds release

Consultez [docs/RELEASE_BUILDS.md](docs/RELEASE_BUILDS.md) pour les instructions détaillées de compilation et de signature (Google Play `.aab`, APK reproductible F-Droid `.apk` et iOS `.ipa`).

> [!TIP]
> Après chaque build Android release, vérifiez avec `aapt2 dump permissions` qu'aucune permission réseau n'est présente dans l'APK final : seules `VIBRATE`, `POST_NOTIFICATIONS` et `SCHEDULE_EXACT_ALARM` doivent apparaître.
