import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Préférences locales de confort terrain pendant une séance active.
@immutable
class TrainingPreferences {
  const TrainingPreferences({
    this.keepScreenOn = true,
    this.restAlertEnabled = true,
    this.hapticFeedbackEnabled = true,
  });

  /// Maintient l'écran allumé tant que l'écran de séance active est ouvert.
  final bool keepScreenOn;

  /// Planifie une notification locale sonore + vibration en fin de repos.
  final bool restAlertEnabled;

  /// Déclenche un retour haptique léger lors de la validation d'une série.
  final bool hapticFeedbackEnabled;

  TrainingPreferences copyWith({
    bool? keepScreenOn,
    bool? restAlertEnabled,
    bool? hapticFeedbackEnabled,
  }) {
    return TrainingPreferences(
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      restAlertEnabled: restAlertEnabled ?? this.restAlertEnabled,
      hapticFeedbackEnabled:
          hapticFeedbackEnabled ?? this.hapticFeedbackEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrainingPreferences &&
        other.keepScreenOn == keepScreenOn &&
        other.restAlertEnabled == restAlertEnabled &&
        other.hapticFeedbackEnabled == hapticFeedbackEnabled;
  }

  @override
  int get hashCode =>
      Object.hash(keepScreenOn, restAlertEnabled, hapticFeedbackEnabled);

  @override
  String toString() {
    return 'TrainingPreferences('
        'keepScreenOn: $keepScreenOn, '
        'restAlertEnabled: $restAlertEnabled, '
        'hapticFeedbackEnabled: $hapticFeedbackEnabled'
        ')';
  }
}

class TrainingPreferencesNotifier extends Notifier<TrainingPreferences> {
  @override
  TrainingPreferences build() => const TrainingPreferences();

  void setKeepScreenOn(bool value) {
    state = state.copyWith(keepScreenOn: value);
  }

  void setRestAlertEnabled(bool value) {
    state = state.copyWith(restAlertEnabled: value);
  }

  void setHapticFeedbackEnabled(bool value) {
    state = state.copyWith(hapticFeedbackEnabled: value);
  }
}

final trainingPreferencesProvider =
    NotifierProvider<TrainingPreferencesNotifier, TrainingPreferences>(
  TrainingPreferencesNotifier.new,
);
