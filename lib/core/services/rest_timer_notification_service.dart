import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Contrat de planification des notifications locales de fin de repos.
abstract class RestTimerNotificationService {
  Future<void> initialize();

  Future<void> scheduleRestEnd({
    required DateTime targetEndAt,
    required String workoutName,
  });

  Future<void> cancelRestEnd();
}

/// Implémentation locale via `flutter_local_notifications` + `timezone`.
///
/// Tous les appels plateforme sont protégés pour ne jamais faire planter les
/// tests unitaires/widgets ou les environnements sans plugin natif.
class FlutterLocalNotificationsRestTimerService
    implements RestTimerNotificationService {
  FlutterLocalNotificationsRestTimerService({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int restTimerNotificationId = 4101;
  static const String _channelId = 'fonte_rest_timer';
  static const String _channelName = 'Minuteur de repos';
  static const String _channelDescription =
      'Alerte sonore et vibration à la fin du temps de repos.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _timeZonesInitialized = false;

  void _ensureTimeZonesInitialized() {
    if (_timeZonesInitialized) return;
    tz_data.initializeTimeZones();
    _timeZonesInitialized = true;
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      _ensureTimeZonesInitialized();
      if (kIsWeb) {
        _initialized = true;
        return;
      }

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: false,
          requestSoundPermission: true,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: false,
          requestSoundPermission: true,
        ),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } on MissingPluginException {
      // Ignoré en environnement de test sans canal natif.
    } on PlatformException {
      // Ignoré si le système refuse ou ne supporte pas l'initialisation.
    } catch (_) {
      // Protection supplémentaire (ex. plateforme desktop non configurée).
    }
  }

  @override
  Future<void> scheduleRestEnd({
    required DateTime targetEndAt,
    required String workoutName,
  }) async {
    if (!targetEndAt.isAfter(DateTime.now())) {
      await cancelRestEnd();
      return;
    }

    try {
      await initialize();
      _ensureTimeZonesInitialized();

      final scheduledDate = tz.TZDateTime.from(targetEndAt.toUtc(), tz.UTC);
      final trimmedName = workoutName.trim();
      final body = trimmedName.isEmpty
          ? 'Série suivante prête.'
          : '$trimmedName — Série suivante prête.';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
      );

      await _plugin.zonedSchedule(
        id: restTimerNotificationId,
        title: 'Repos terminé',
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on MissingPluginException {
      // Ignoré en environnement de test sans canal natif.
    } on PlatformException {
      // Ignoré si la permission d'alarme exacte/notification n'est pas accordée.
    } catch (_) {
      // Protection supplémentaire contre les erreurs plateforme.
    }
  }

  @override
  Future<void> cancelRestEnd() async {
    try {
      await _plugin.cancel(id: restTimerNotificationId);
    } on MissingPluginException {
      // Ignoré en environnement de test sans canal natif.
    } on PlatformException {
      // Ignoré si le canal natif renvoie une erreur.
    } catch (_) {
      // Protection supplémentaire.
    }
  }
}

final restTimerNotificationServiceProvider =
    Provider<RestTimerNotificationService>(
  (ref) => FlutterLocalNotificationsRestTimerService(),
);
