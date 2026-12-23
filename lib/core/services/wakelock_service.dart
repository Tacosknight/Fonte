import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Service de maintien d'écran allumé (wakelock) pendant une séance active.
abstract class WakelockService {
  Future<void> setEnabled(bool enabled);
}

/// Implémentation concrète reposant sur `wakelock_plus`.
class WakelockPlusService implements WakelockService {
  const WakelockPlusService();

  @override
  Future<void> setEnabled(bool enabled) async {
    try {
      await WakelockPlus.toggle(enable: enabled);
    } on MissingPluginException {
      // Ignoré en tests unitaires / widgets sans canal plateforme.
    } on PlatformException {
      // Ignoré si la plateforme refuse le wakelock.
    } catch (_) {
      // Protection supplémentaire.
    }
  }
}

final wakelockServiceProvider = Provider<WakelockService>(
  (ref) => const WakelockPlusService(),
);
