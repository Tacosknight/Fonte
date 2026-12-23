# AGENTS.md — Règles absolues d'architecture et de développement pour Fonte

Toute contribution (humaine ou agentique) sur le projet **Fonte** doit respecter strictement les règles suivantes sans aucune exception.

---

## 1. 100 % Local — Zéro Réseau, Zéro Tracking, Zéro IAP

- **Zéro requête réseau :** Aucune requête HTTP/HTTPS, aucun appel API, aucun SDK cloud, aucun compte utilisateur, aucune authentification, aucune télémétrie, aucun analytics, aucun crash reporter distant et aucun SDK publicitaire.
- **Zéro permission `INTERNET` en release Android :** `android/app/src/main/AndroidManifest.xml` (ainsi que le manifeste de production) ne doit **jamais** déclarer `android.permission.INTERNET` ni `android.permission.ACCESS_NETWORK_STATE`. (Seul `android/app/src/debug/AndroidManifest.xml` peut la conserver pour le hot-reload Flutter en debug.)
- **Polices et assets 100 % embarqués :** Les polices `Space Grotesk`, `Inter` et `JetBrains Mono` doivent être incluses localement en `.ttf` dans `assets/fonts/`. Il est **interdit** d'utiliser le chargement réseau de `google_fonts`.
- **Zéro IAP, zéro abonnement, zéro bride :** Aucun achat intégré (`in_app_purchase`, RevenueCat, etc.), aucun paywall et aucune limite artificielle sur le nombre de routines, d'exercices personnalisés, de séances enregistrées ou de graphiques.

---

## 2. Traduction Flutter native et responsive des maquettes Stitch

- **Widgets Flutter natifs obligatoires :** Traduire les maquettes en composants natifs idiomatiques (`ThemeData` centralisé + `ThemeExtension`, `SafeArea`, `Scaffold`, `ListView` / `CustomScrollView`, `LayoutBuilder`, `Expanded`, `Flexible`, `Wrap`, `NavigationBar` / barre custom responsive).
- **Interdiction absolue des dimensions figées issues du HTML :** Ne jamais copier les largeurs ou hauteurs en pixels bruts héritées des exports HTML/Tailwind (ex. `min-h-[884px]`, `max-w-md`, `w-[390px]`, hauteurs fixes de cartes contenant du texte). Les mises en page doivent s'adapter proprement de l'écran compact (`360 dp`) aux grands téléphones et au grossissement de police système (`MediaQuery.textScaler`).
- **Fidélité stricte à `DESIGN.md` :**
  - Mode sombre natif exclusif (surface `#0E1012`, cartes `#181B20`, bordures `1 dp #272B33`, accent `#FF5A1F`).
  - `FontFeature.tabularFigures()` obligatoire sur **tous** les chiffres affichés en `JetBrains Mono`.
  - Cibles tactiles effectives d'au moins **`48×48 dp`** sur toutes les commandes interactives critiques en salle.
  - Zéro ombre portée diffuse (`elevation: 0`), zéro `BackdropFilter`, zéro dégradé lourd.

---

## 3. Isolement strict du dossier `docs/stitch/`

- Le dossier `docs/stitch/` (exports HTML/CSS et captures Google Stitch) est **strictement une référence de design** à usage documentaire.
- **Interdiction absolue de le référencer dans `pubspec.yaml`** (ni sous `assets:`, ni ailleurs) afin de ne jamais embarquer les fichiers de maquettes dans le binaire APK/AAB/IPA.
- Aucun code Dart ne doit lire, importer ou dépendre de fichiers présents dans `docs/stitch/`.

---

## 4. Persistance instantanée & Résilience en séance

- **Écriture immédiate dans SQLite :** Chaque série ajoutée, modifiée ou cochée pendant une séance active, ainsi que l'état du chrono et du minuteur de repos, doit être persisté immédiatement en base locale (SQLite / Drift).
- **Reprise transparente après arrêt OS :** Si Android ou iOS tue l'application en arrière-plan entre deux séries, la relance doit restaurer la séance active exactement à l'état quitté, sans perte de données.

---

## 5. Précision mathématique & Tests unitaires

- Les calculs de **1RM estimé** (Epley, Brzycki), l'**algorithme de répartition et d'arrondi des disques** (par barre et inventaire de disques disponibles), le **générateur d'échauffement**, le **tonnage**, les **séries effectives** et la **détection des PR** doivent vivre dans des classes Dart pures (sans dépendance Flutter ni SQLite) couvertes à **100 % par des tests unitaires**.

---

## 6. Architecture logicielle

- **Clean Architecture par module (feature-first)** avec **Riverpod** :
  - `lib/core/` : thème (`ThemeData` + tokens `DESIGN.md`), base SQLite locale, utilitaires de formatage français (`kg`/`lb`, virgule décimale, espaces insécables), calculs mathématiques purs.
  - `lib/features/routines/` : accueil, bilan hebdomadaire, CRUD et éditeur de routines (avec supersets et réordonnancement).
  - `lib/features/active_workout/` : séance active, saisie instantanée, minuteur de repos, calculateur de disques.
  - `lib/features/exercises/` : catalogue local (120+ exercices pré-chargés en français), recherche instantanée, filtres muscles/équipement, création d'exercices personnalisés.
  - `lib/features/analytics/` : onglet Progrès (`Force`, `Muscles`, `Corps`), courbes 1RM, séries effectives 7j, records récents.
  - `lib/features/backup_migration/` : Profil & Données, calendrier mensuel, statistiques locales, import CSV (`Strong`, `Hevy`, standard), export/restauration `.json` / `.csv`.
