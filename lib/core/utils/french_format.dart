/// Utilitaires de formatage français (virgule décimale, espace insécable,
/// chronomètres et dates relatives) conformes à `DESIGN.md`.
abstract final class FrenchFormat {
  static const String nbsp = '\u00A0';

  /// Formate un tonnage en tonnes avec virgule décimale (ex. `18,4 t`, `0,0 t`).
  static String tonnageInTonnes(double volumeKg) {
    final tonnes = volumeKg <= 0 ? 0.0 : volumeKg / 1000.0;
    final formatted = tonnes.toStringAsFixed(1).replaceAll('.', ',');
    return '$formatted${nbsp}t';
  }

  /// Formate une charge en kg sans décimales superflues (ex. `82,5`, `60`).
  static String weightInput(double? weightKg) {
    if (weightKg == null) return '';
    if (weightKg == weightKg.roundToDouble()) {
      return weightKg.toInt().toString();
    }
    var str = weightKg.toStringAsFixed(2);
    if (str.endsWith('0')) {
      str = str.substring(0, str.length - 1);
    }
    return str.replaceAll('.', ',');
  }

  /// Parse une saisie de charge acceptant la virgule ou le point décimal.
  static double? parseWeight(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  /// Formate une durée écoulée en `HH:MM:SS` (ex. `00:34:18`).
  static String elapsedHms(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(hours)}:${two(minutes)}:${two(seconds)}';
  }

  /// Formate un compte à rebours en `MM:SS` (ex. `01:14`).
  static String countdownMs(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(minutes)}:${two(seconds)}';
  }

  /// Formate la date relative de la dernière exécution d'une routine.
  static String lastPerformed(DateTime? date, {DateTime? now}) {
    if (date == null) return 'Jamais réalisée';
    final ref = now ?? DateTime.now();
    final diffDays = ref.difference(date).inDays;
    if (diffDays <= 0) return 'Dernière : aujourd’hui';
    if (diffDays == 1) return 'Dernière : hier';
    return 'Dernière : il y a $diffDays jours';
  }

  /// Formate une référence de série précédente (ex. `80 × 8`, `82,5 × 6` ou `—`).
  static String previousSet(double? weightKg, int? reps) {
    if (weightKg == null || reps == null) return '—';
    return '${weightInput(weightKg)} × $reps';
  }
}
