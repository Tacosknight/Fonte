/// Formules supportées pour l'estimation du 1RM.
enum OneRmFormula {
  epley('Epley'),
  brzycki('Brzycki');

  const OneRmFormula(this.labelFr);

  final String labelFr;
}

/// Unités de charge supportées par Fonte.
enum WeightUnit {
  kg('kg'),
  lb('lb');

  const WeightUnit(this.symbol);

  final String symbol;
}

/// Fonctions mathématiques pures (zéro dépendance Flutter / SQLite) pour
/// les calculs de force, 1RM estimé, tonnage et conversions kg/lb.
abstract final class StrengthMath {
  static const double kgToLbFactor = 2.20462262185;

  /// Convertit une charge en kilogrammes vers des livres.
  static double kgToLb(double kg) => kg * kgToLbFactor;

  /// Convertit une charge en livres vers des kilogrammes.
  static double lbToKg(double lb) => lb / kgToLbFactor;

  /// Convertit une charge entre deux [WeightUnit].
  static double convertWeight(
    double value, {
    required WeightUnit from,
    required WeightUnit to,
  }) {
    if (from == to) return value;
    return from == WeightUnit.kg ? kgToLb(value) : lbToKg(value);
  }

  /// Calcule le volume (tonnage) d'une série : `weightKg * reps`.
  static double setVolume({
    required double weightKg,
    required int reps,
  }) {
    if (weightKg <= 0 || reps <= 0) return 0.0;
    return weightKg * reps;
  }

  /// Estime le 1RM selon la formule choisie ([OneRmFormula.epley] ou [OneRmFormula.brzycki]).
  ///
  /// - Retourne `0.0` si `weightKg <= 0` ou `reps <= 0`.
  /// - Retourne `weightKg` si `reps == 1`.
  /// - Pour Brzycki au-delà de 36 reps, le dénominateur est borné à `1` pour
  ///   garantir la monotonie sans division par zéro.
  static double estimateOneRm({
    required double weightKg,
    required int reps,
    OneRmFormula formula = OneRmFormula.epley,
  }) {
    if (weightKg <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weightKg;

    switch (formula) {
      case OneRmFormula.epley:
        return weightKg * (1.0 + reps / 30.0);
      case OneRmFormula.brzycki:
        final denominator = reps >= 37 ? 1.0 : (37.0 - reps);
        return weightKg * (36.0 / denominator);
    }
  }
}
