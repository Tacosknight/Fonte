---
name: "Fonte — Chronographe Industriel"
description: "Système de design sombre haute lisibilité d'inspiration chronographe industriel pour l'entraînement de force 100% local."
---

## Overview

**Fonte** incarne la précision mécanique d'un chronographe de sport industriel. Conçu pour les salles de musculation souvent peu éclairées et les écrans OLED, le système privilégie une lisibilité immédiate sous fatigue physique, des zones tactiles généreuses adaptées au pouce et une hiérarchie stricte entre les intitulés d'exercices et les données chiffrées.

L'esthétique repose sur des surfaces carbone mat sans reflets, des cartes gris acier délimitées par des bordures nettes de `1px`, et un orange signal haute visibilité réservé à l'action principale et à l'état actif. Aucun halo néon, aucun flou vitreux et aucun dégradé lourd ne viennent perturber la lecture.

## Colors

La palette est exclusivement pensée pour le mode sombre (`dark-mode-first`) afin de maximiser le contraste en salle et d'économiser la batterie OLED. Le fond carbone profond (`#0E1012`) évite le noir pur `#000000` pour limiter la halation du texte clair.

- **Signal Orange (`primary: #FF5A1F`) :** Action principale (« Démarrer une séance libre »), onglet actif et repères d'engagement. Associé au texte carbone `#0E1012` pour un contraste net supérieur à 6:1.
- **Surfaces Carbone & Acier :** `surface` (`#0E1012`) pour le fond d'écran, `surface-container` (`#181B20`) pour les cartes de routines et statistiques, `surface-container-high` (`#1F2329`) pour les états survolés ou badges mats.
- **Statuts Techniques :** `success` (`#22C55E`) pour les séries validées et l'indicateur hors-ligne, `gold-pr` (`#EAB308`) pour les records personnels (PR), `error` (`#FF5449`) pour les alertes ou suppressions.

```yaml
colors:
  primary: "#FF5A1F"
  on-primary: "#0E1012"
  surface: "#0E1012"
  on-surface: "#F4F5F7"
  on-surface-variant: "#949BA6"
  surface-container: "#181B20"
  surface-container-high: "#1F2329"
  outline: "#3A404D"
  outline-variant: "#272B33"
  success: "#22C55E"
  on-success: "#0E1012"
  gold-pr: "#EAB308"
  on-gold-pr: "#0E1012"
  error: "#FF5449"
  on-error: "#0E1012"
```

## Typography

La typographie associe la géométrie tendue de **Space Grotesk** pour les titres et le mot-symbole, la neutralité fonctionnelle d'**Inter** pour les libellés et sous-titres d'exercices, et **JetBrains Mono** en chiffres tabulaires (`tabular-nums`) pour toutes les charges, répétitions, séries, durées et tonnages.

```yaml
typography:
  display-lg:
    fontFamily: "Space Grotesk"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Space Grotesk"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Space Grotesk"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Space Grotesk"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.2px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-lg:
    fontFamily: "JetBrains Mono"
    fontSize: 18px
    fontWeight: 700
    lineHeight: 22px
    letterSpacing: -0.3px
  mono-md:
    fontFamily: "JetBrains Mono"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: -0.1px
  mono-sm:
    fontFamily: "JetBrains Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
```

## Layout & Spacing

L'interface mobile (`390px`) suit une grille fluide à une colonne (avec rangées à 3 colonnes égales pour les indicateurs hebdomadaires) calée sur un pas strict de `4px` / `8px`. Les marges latérales de page sont fixées à `16px`, l'espacement entre sections majeures à `24px`, et l'espacement interne des cartes à `16px`. Les cibles interactives principales respectent une hauteur minimale de `48px` à `56px` pour être manipulées sans erreur entre deux séries.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 20px
  section: 24px
  page: 16px
```

## Elevation & Depth

La hiérarchie visuelle repose exclusivement sur le contraste tonal entre `surface` (`#0E1012`) et `surface-container` (`#181B20`), renforcé par des bordures nettes de `1px` (`outline-variant: #272B33`). Aucune ombre portée diffuse, aucun effet de verre (`backdrop-blur`) et aucun halo lumineux ne sont utilisés.

## Shapes

Les cartes de routines, conteneurs de statistiques et boutons principaux adoptent un rayon de `12px` (`md`). Les éléments imbriqués (icônes encadrées, boutons compacts) descendent d'un cran à `8px` (`DEFAULT`), tandis que les badges de statut local/hors-ligne utilisent une pilule complète (`full`).

```yaml
rounded:
  sm: 6px
  DEFAULT: 8px
  md: 12px
  lg: 16px
  full: 9999px
```

## Motion & Micro-interaction

Les transitions sont sèches, mécaniques et instantanées, évoquant le déclic d'un poussoir de chronographe. Les changements d'état (appui sur bouton, sélection d'onglet) s'exécutent en `100ms` sans rebond.

```yaml
motion:
  press:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  view-switch:
    duration: 180ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

Le ton est direct, sobre, factuel et respectueux de l'effort sportif : zéro verbiage motivationnel creux, zéro jargon marketing.

- **Langue & Casse :** Français intégral, casse de phrase (« Démarrer une séance libre », « Mes routines (Illimité) »).
- **Données chiffrées :** Toujours en police monospace tabulaire avec espaces insécables avant les unités françaises (`18,4 t`, `3 / 4`, `6 sem.`, `5 exos`).
- **État vide :** Clair et orienté action immédiate, rappelant l'absence de limite et la compatibilité d'import (`Strong` / `Hevy`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`

## Do's and Don'ts

- **À faire :** Utiliser `tabular-nums` sur tous les chiffres monospace ; conserver les bordures `1px` `#272B33` sur les cartes `#181B20` ; garder des cibles tactiles généreuses (`min-h-[48px]`).
- **À éviter :** Ne jamais utiliser de dégradés lourds, de lueurs néon (`box-shadow` coloré), de `backdrop-blur`, ni de fond noir pur `#000000`.
