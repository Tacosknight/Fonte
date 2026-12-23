import 'package:material_ui/material_ui.dart';

/// Tokens d'espacement stricts sur pas 4 dp / 8 dp (`DESIGN.md`).
abstract final class FonteSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double section = 24;
  static const double page = 16;

  /// Cible tactile minimale obligatoire en salle.
  static const double minTouchTarget = 48;
  static const double heroButtonHeight = 56;
}

/// Rayons de bordure exacts (`DESIGN.md`).
abstract final class FonteRadius {
  static const double sm = 6;
  static const double base = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double full = 9999;

  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderBase = BorderRadius.all(Radius.circular(base));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderFull = BorderRadius.all(Radius.circular(full));
}

/// Transitions mécaniques chronographe (`DESIGN.md`).
abstract final class FonteMotion {
  static const Duration pressDuration = Duration(milliseconds: 100);
  static const Curve pressCurve = Curves.easeOut;

  static const Duration viewSwitchDuration = Duration(milliseconds: 180);
  static const Curve viewSwitchCurve = Cubic(0.2, 0.0, 0.0, 1.0);
}
