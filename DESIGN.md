# DESIGN.md — Fonte (Chronographe Industriel)

Système de design strict extrait de l'intégralité des 10 maquettes Google Stitch et de `fonte_design_system.md`. Toute interface Flutter de **Fonte** doit respecter ces tokens au pixel logique près (`dp`/`sp`), en mode sombre natif exclusif (`dark-mode-first`).

---

## 1. Philosophie visuelle

- **Esthétique :** Chronographe sportif industriel, mat, haute lisibilité en salle peu éclairée et sur écran OLED.
- **Hiérarchie plate :** Contraste tonal entre carbone (`#0E1012`) et gris acier (`#181B20` / `#1F2329`), délimité par des bordures nettes de `1 dp`.
- **Interdictions visuelles :**
  - Jamais de noir pur `#000000` (halation sur OLED).
  - Jamais d'ombre portée diffuse (`elevation: 0` partout).
  - Jamais de `BackdropFilter` / glassmorphisme, de halo néon (`BoxShadow` coloré) ni de dégradé lourd.

---

## 2. Palette hexadécimale exacte

### 2.1 Couleurs sémantiques principales (`ColorScheme` & `ThemeExtension`)

| Token | Hex | ARGB Flutter | Rôle |
| :--- | :--- | :--- | :--- |
| `primary` | `#FF5A1F` | `Color(0xFFFF5A1F)` | Orange signal : CTA principal, onglet actif, chip active, courbe 1RM, bracket superset, jours actifs du calendrier, switchs |
| `onPrimary` | `#0E1012` | `Color(0xFF0E1012)` | Texte et icônes sur `primary` (contraste > 6:1) |
| `surface` | `#0E1012` | `Color(0xFF0E1012)` | Fond d'écran principal (carbone profond), champs texte actifs |
| `onSurface` | `#F4F5F7` | `Color(0xFFF4F5F7)` | Texte principal et valeurs chiffrées actives |
| `onSurfaceVariant` | `#949BA6` | `Color(0xFF949BA6)` | Libellés secondaires, sous-titres, métadonnées, onglets/icônes inactifs |
| `surfaceContainer` | `#181B20` | `Color(0xFF181B20)` | Cartes, barre de navigation basse, bandeau minuteur de repos, barre de recherche, chips inactives |
| `surfaceContainerHigh` | `#1F2329` | `Color(0xFF1F2329)` | États survolés/pressés, série active, cadres d'icônes imbriqués, pistes de barres de progression, ligne mise en avant (Import CSV) |
| `outline` | `#3A404D` | `Color(0xFF3A404D)` | Bordures de boutons secondaires, série active, stepper `-/+`, poignée de bottom sheet (`drag handle`) |
| `outlineVariant` | `#272B33` | `Color(0xFF272B33)` | Bordures `1 dp` des cartes, séparateurs de listes, bordures de top/bottom bar, grille de graphiques, inputs inactifs |
| `success` | `#22C55E` | `Color(0xFF22C55E)` | Séries validées, icône bouclier hors-ligne, bordure carte confidentialité, badge delta positif, barres de volume optimal |
| `onSuccess` | `#0E1012` | `Color(0xFF0E1012)` | Icône/texte sur fond `success` |
| `goldPr` | `#EAB308` | `Color(0xFFEAB308)` | Badge `PR` sur série record, icône trophée des records récents |
| `onGoldPr` | `#0E1012` | `Color(0xFF0E1012)` | Texte `PR` sur `goldPr` |
| `error` | `#FF5449` | `Color(0xFFFF5449)` | Erreurs, alertes et actions destructives |
| `onError` | `#0E1012` | `Color(0xFF0E1012)` | Texte/icône sur `error` |

### 2.2 Surfaces teintées (transparences exactes)

| Usage | Couleur | ARGB Flutter |
| :--- | :--- | :--- |
| Fond de ligne de série validée (`bg-success/10`) | `success` à 10 % | `Color(0x1A22C55E)` |
| Cadre bouclier confidentialité & badge delta `+11,5 %` (`bg-success/15`) | `success` à 15 % | `Color(0x2622C55E)` |
| Cadre icône Import CSV mis en avant (`bg-primary/15`) | `primary` à 15 % | `Color(0x26FF5A1F)` |

### 2.3 Couleurs techniques du calculateur de disques (`CustomPainter`)

| Élément | Hex | ARGB Flutter |
| :--- | :--- | :--- |
| Disque 25 kg (standard IPF) | `#FF5449` | `Color(0xFFFF5449)` |
| Disque 20 kg | `#3B82F6` | `Color(0xFF3B82F6)` |
| Disque 15 kg (standard IPF) | `#EAB308` | `Color(0xFFEAB308)` |
| Disque 10 kg | `#22C55E` | `Color(0xFF22C55E)` |
| Disque 5 kg | `#F4F5F7` | `Color(0xFFF4F5F7)` |
| Disque 2,5 kg | `#FF5A1F` | `Color(0xFFFF5A1F)` |
| Disque 1,25 kg | `#949BA6` | `Color(0xFF949BA6)` |
| Barre & embout (`shaft` / `end-cap`) | `#3A404D` | `Color(0xFF3A404D)` |
| Manchon (`sleeve`) | `#272B33` | `Color(0xFF272B33)` |
| Bague interne (`collar`) | `#949BA6` | `Color(0xFF949BA6)` |
| Stop-disque (`lock`) | `#F4F5F7` | `Color(0xFFF4F5F7)` |
| Contour des disques (`stroke`) | `#0E1012` | `Color(0xFF0E1012)` |

---

## 3. Polices & Hiérarchie typographique

### 3.1 Familles de polices (embarquées 100 % localement)

Les trois familles doivent être embarquées en fichiers `.ttf` dans `assets/fonts/` et déclarées dans `pubspec.yaml` (aucun téléchargement réseau `google_fonts` au runtime) :

1. **Space Grotesk** (`w600`, `w700`) — Titres d'écran, sections et mot-symbole `Fonte`.
2. **Inter** (`w400`, `w500`, `w600`) — Intitulés d'exercices, libellés, corps de texte, boutons et navigation.
3. **JetBrains Mono** (`w500`, `w600`, `w700`) — Toutes les données numériques (charges, reps, séries, durées, chronos, 1RM, volumes, dates chiffrées). **Toujours** appliquer `fontFeatures: [FontFeature.tabularFigures()]`.

### 3.2 Échelle typographique stricte

| Token | Famille | Taille (`sp`) | Poids | Hauteur de ligne (`height`) | Espacement (`letterSpacing`) | Usage principal |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `display-lg` | Space Grotesk | 36 | `w700` | 42 (`1.17`) | `-0.5` | Grands affichages / tablettes |
| `display-lg-mobile` | Space Grotesk | 28 | `w700` | 34 (`1.21`) | `-0.4` | Titres principaux d'onglets (`Fonte`, `Exercices`, `Progrès`, `Profil & Données`) ; version `JetBrains Mono` pour la charge cible `87,5 kg` |
| `headline-lg` | Space Grotesk | 22 | `w700` | 28 (`1.27`) | `-0.3` | Titre de modale (`Calculateur de disques`) ; version `JetBrains Mono` pour la métrique 1RM `132,5 kg` |
| `headline-md` | Space Grotesk | 18 | `w600` | 24 (`1.33`) | `-0.2` | Titres de sections, nom de séance/exercice actif, titre mois calendrier, champ titre routine |
| `title-md` | Inter | 16 | `w600` | 22 (`1.375`) | `0.0` | Noms de routines, noms d'exercices en liste, texte de CTA héro, titre d'état vide |
| `body-md` | Inter | 14 | `w400` | 20 (`1.43`) | `0.0` | Lignes de réglages, champ de recherche |
| `body-sm` | Inter | 13 | `w400` | 18 (`1.38`) | `0.0` | Sous-titres d'exercices (`Barre · Pectoraux`), aperçu d'exercices de routine, barres de volume musculaire |
| `label-lg` | Inter | 14 | `w600` | 20 (`1.43`) | `0.0` | Libellés de boutons primaires et secondaires pleine largeur |
| `label-md` | Inter | 12 | `w500` | 16 (`1.33`) | `+0.1` | Boutons compacts (`+ Nouvelle`, `+ Créer`, `Terminer`), chips muscles, en-têtes de groupes de paramètres |
| `label-sm` | Inter | 12 | `w500` | 14 (`1.17`) | `+0.2` | Navigation basse, badges statut, en-têtes de colonnes de grille, chips équipement, onglets segmentés, `SUPERSET` (en Mono Bold) |
| `mono-lg` | JetBrains Mono | 18 | `w700` | 22 (`1.22`) | `-0.3` | Valeurs KPI hebdomadaires (`3 / 4`, `18,4 t`, `6 sem.`) |
| `mono-md` | JetBrains Mono | 14 | `w600` | 18 (`1.29`) | `-0.1` | Inputs Kg/Reps, minuteur de repos (`Repos · 01:14`), numéros de série, échauffements, conversion rapide |
| `mono-sm` | JetBrains Mono | 12 | `w500` | 16 (`1.33`) | `0.0` | Chrono séance (`00:34:18`), historique précédent (`80 × 8`), 1RM en liste, dates calendrier, pilules de période (`1M`, `3M`), badges routine |

### 3.3 Conventions typographiques françaises

- Langue : **Français intégral**, casse de phrase (*« Démarrer une séance libre »*, *« Mes routines (Illimité) »*).
- Décimales avec virgule et espace insécable avant les unités : `87,5 kg`, `18,4 t`, `0,0 t`, `+11,5 %`, `6 sem.`, `5 exos`.
- Ton : sobre, direct, factuel — zéro verbiage motivationnel ou marketing.

---

## 4. Rayons de bordure (`BorderRadius`)

| Token | Valeur (`dp`) | Usage |
| :--- | :---: | :--- |
| `sm` | `6` | Badge de série d'échauffement (`E`) |
| `base` (`DEFAULT`) | `8` | Cadres d'icônes imbriqués, boutons compacts, champs texte de grille, chips équipement, lignes de série, badges de config routine, élément actif d'un segmented control |
| `md` | `12` | Cartes (`card-elevated`, `card-interactive`, `card-action`), boutons pleine largeur, barre de recherche, conteneur segmented control, cartes de listes groupées |
| `lg` | `16` | Coins supérieurs des bottom sheets modales (`Calculateur de disques`, sélecteurs) |
| `full` | `9999` | Pilules de statut, chips groupes musculaires, chips poids de barre, boutons pill en top bar (`Terminer`, `+ Créer`), pilules `-15s`/`+15s`/`Passer`, barres de progression, cercles du calendrier, switchs, badge `PR` |

---

## 5. Espacements, Grille & Cibles tactiles

Système calé sur un pas strict de **`4 dp` / `8 dp`** :

| Token | Valeur (`dp`) | Usage |
| :--- | :---: | :--- |
| `xs` | `4` | Micro-espacements (icône + label, lignes internes de grille, padding segmented control, écart chips) |
| `sm` | `8` | Écart entre cartes KPI (3 colonnes), entre chips de barre, entre boutons d'action empilés |
| `md` | `12` | Padding des cartes KPI, écart entre cartes de routine, padding vertical des barres sticky |
| `lg` | `16` | Padding interne standard des cartes, marges horizontales de page (`page`), écart entre cartes d'exercices |
| `xl` | `20` | Padding interne des cartes d'état vide (`card-action`), padding horizontal des CTA principaux |
| `section` | `24` | Espacement vertical entre sections majeures |
| `page` | `16` | Marge horizontale gauche/droite de chaque écran |

### Règles de responsivité et d'accessibilité tactile
- **Cibles tactiles :** Minimum **`48×48 dp`** sur toutes les commandes critiques en séance (validation de série, stepper `-/+`, boutons principaux, onglets de navigation). Pour les icônes visuellement compactes (`36–40 dp` sur les maquettes), garantir une zone tactile effective ≥ `48×48 dp` (`MaterialTapTargetSize.padded` ou `InkWell` étendu).
- **Contraintes fluides :** Aucune largeur/hauteur d'écran figée (`min-h-[884px]` ou `max-w-md` ne doivent jamais être codés en dur). Utiliser `SafeArea`, `Expanded`, `Flexible`, `Wrap`, `ListView` / `CustomScrollView`.

---

## 6. Transitions & Micro-interactions

| Token | Durée | Courbe Flutter | Usage |
| :--- | :---: | :--- | :--- |
| `press` | `100 ms` | `Curves.easeOut` | Clic mécanique de bouton, changement d'état de série, bascule d'onglet/chip (léger scale `0.99` à l'appui, zéro rebond) |
| `view-switch` | `180 ms` | `Cubic(0.2, 0.0, 0.0, 1.0)` | Transitions entre vues, ouverture de modales |

---

## 7. Styles de boutons, cartes & composants clés

### 7.1 Boutons

| Variante | Fond | Bordure | Texte / Icône | Hauteur min. | Rayon | Exemples |
| :--- | :--- | :--- | :--- | :---: | :---: | :--- |
| **Primary Hero** | `#FF5A1F` | Aucune | `#0E1012` (`title-md` + icône `22 dp` remplie) | `56 dp` | `12 dp` | `Démarrer une séance libre` |
| **Primary Standard** | `#FF5A1F` | Aucune | `#0E1012` (`label-lg`) | `48 dp` | `12 dp` | `Créer une routine`, `Enregistrer la routine`, `Démarrer une séance` |
| **Primary Pill** | `#FF5A1F` | Aucune | `#0E1012` (`label-md`) | `40 dp` (hit `48 dp`) | `full` | `Terminer`, `+ Créer` |
| **Secondary Outlined** | `#181B20` | `1 dp #3A404D` | `#F4F5F7` (`label-lg` ou `label-md`) | `48 dp` (ou `40 dp` compact) | `12 dp` (ou `8 dp`) | `+ Ajouter un exercice`, `+ Nouvelle`, `Configurer mes disques disponibles` |
| **Secondary Muted** | `#1F2329` | `1 dp #3A404D` ou `#272B33` | `#F4F5F7` / `#949BA6` | `48 dp` / `40 dp` | `12 dp` / `8 dp` | `Importer depuis Strong / Hevy`, `+ Ajouter une série`, `Lier en Superset` |
| **Text Primary** | Transparent | Aucune | `#FF5A1F` (`label-lg`) | `40 dp` (hit `48 dp`) | `8 dp` | `Enregistrer` (top bar éditeur) |
| **Icon Button** | `#181B20` ou `#1F2329` | `1 dp #272B33` (`#3A404D` stepper) | `#949BA6` ou `#F4F5F7` (`18–22 dp`) | `48×48 dp` (stepper) / `36–40 dp` visuel | `8 dp` | Fermer, retour, calculateur, `more_vert`, stepper `-/+` |

### 7.2 Cartes

- **Carte métrique / standard (`card-elevated`) :** Fond `#181B20`, bordure `1 dp #272B33`, rayon `12 dp`, padding `12 dp` (KPI) ou `16 dp` (graphiques, calendrier, barre, métadonnées routine).
- **Carte routine interactive (`card-interactive`) :** Fond `#181B20`, bordure `1 dp #272B33`, rayon `12 dp`, padding `16 dp`. À gauche : titre (`title-md`), aperçu exercices (`body-sm`, `#949BA6`), date relative (`mono-sm`, `#949BA6`). À droite : carré `44×44 dp` `#1F2329` bordure `#272B33` rayon `8 dp` contenant `play_arrow` en `#FF5A1F`.
- **Carte exercice active (`card-action`) :** Fond `#181B20`, bordure `1 dp #272B33`, rayon `12 dp`, padding `16 dp`. En-tête (nom `headline-md`, note `mono-sm`, icônes calculateur + menu), grille de séries flexible 5 colonnes (`flex: 2, 3, 3, 2, 2` pour `Série | Précédent | Kg | Reps | OK`), bouton `+ Ajouter une série` en pied.
  - *Ligne validée :* fond `#22C55E` @ 10 %, bouton `OK` fond `#22C55E` / check `#0E1012`. Badge `PR` en pilule `#EAB308` / `#0E1012` à côté de la charge record. Série échauffement avec badge `E` (`#1F2329`, `radius 6 dp`).
  - *Ligne active :* fond `#1F2329`, bordure `1 dp #3A404D`, numéro de série `#FF5A1F` bold, inputs fond `#0E1012` / bordure `#3A404D`.
  - *Ligne en attente :* fond transparent, texte `#949BA6`, inputs fond `#0E1012` / bordure `#272B33`.
- **Carte confidentialité (Profil) :** Fond `#181B20`, bordure **`1 dp #22C55E`**, rayon `12 dp`, padding `16 dp`, cadre bouclier `#22C55E` @ 15 % + titre `100 % sur votre appareil` + compteur `mono-sm` (`... · 0 octet transmis`).
- **Carte liste groupée :** Fond `#181B20`, bordure `1 dp #272B33`, rayon `12 dp`, séparateurs internes `1 dp #272B33` (`Exercices`, `Profil & Données`, `Séries d'échauffement`).
- **Lien Superset (Éditeur de routine) :** Accolade verticale `#FF5A1F` (`2 dp`) à gauche des cartes liées, label `SUPERSET` pivoté à `-90°` en `JetBrains Mono` bold `#FF5A1F`.

### 7.3 Navigation & Contrôles

- **Barre de navigation basse :** Fond `#181B20`, bordure supérieure `1 dp #272B33`, 4 onglets égaux (`Séances`, `Exercices`, `Progrès`, `Profil`). Icônes Material Symbols `22 dp` (remplie en `#FF5A1F` si actif, contour `#949BA6` si inactif) + `label-sm`.
- **Bandeau minuteur de repos (Séance active) :** Fond `#181B20`, bordure inférieure `1 dp #272B33`, compteur `Repos · MM:SS` (`mono-md`), pilules `-15s`, `+15s`, `Passer`, et barre de progression `4 dp` (`#1F2329` fond, `#FF5A1F` remplissage).
- **Contrôle segmenté (`Force | Muscles | Corps` et `kg | lb`) :** Conteneur `radius 12 dp`, bordure `1 dp #272B33`, padding `4 dp`, segment actif `radius 8 dp`.
- **Graphique 1RM (`Progrès`) :** Grille horizontale `1 dp #272B33`, axe Y `JetBrains Mono 10 sp #949BA6`, ligne `#FF5A1F` (`2.5 dp`), points rayon `4 dp` (`stroke 2 dp #0E1012`), dernier point rayon `5 dp` (`stroke 2 dp #F4F5F7`).

---

## 8. États vides (3 écrans de référence)

Tous les états vides utilisent une carte `card-action` (`bg #181B20`, `border 1 dp #272B33`, `radius 12 dp`, padding `20 dp`), une icône `24 dp` dans un cadre `48×48 dp` (`bg #1F2329`, `border 1 dp #272B33`, `radius 8 dp`, couleur `#949BA6`), un message `title-md` `#F4F5F7`, et au moins un bouton d'action immédiate pleine largeur (`minHeight: 48 dp`) :

| Écran | Contexte conservé | Icône | Message | Actions |
| :--- | :--- | :--- | :--- | :--- |
| **Accueil — État vide** | En-tête `Fonte` + badge local, bande KPI à zéro (`0 / 4`, `0,0 t`, `0 sem.`), CTA `Démarrer une séance libre`, titre `Mes routines (Illimité)` | `playlist_add` | *Aucune routine créée — Créez vos programmes sans aucune limite* | 1. Primary : `Créer une routine`<br>2. Secondary Muted (`upload_file`) : `Importer depuis Strong / Hevy` |
| **Exercices — Aucun résultat** | En-tête `Exercices` + `+ Créer`, barre de recherche avec requête active, deux bandes de filtres | `search_off` | *Aucun exercice trouvé pour cette recherche* | 1. Primary : `Créer cet exercice personnalisé` |
| **Progrès — État vide** | En-tête `Progrès` + contrôle segmenté `Force \| Muscles \| Corps` | `monitoring` | *Complétez 2 séances sur un exercice pour voir apparaître votre courbe de progression locale.* | 1. Primary (`play_arrow`) : `Démarrer une séance` |
