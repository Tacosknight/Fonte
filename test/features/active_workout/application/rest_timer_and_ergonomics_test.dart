import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/services/rest_timer_notification_service.dart';
import 'package:fonte/core/services/training_preferences_provider.dart';
import 'package:fonte/core/services/wakelock_service.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/active_workout/application/active_workout_controller.dart';
import 'package:fonte/features/active_workout/presentation/active_workout_screen.dart';
import 'package:material_ui/material_ui.dart';

class ScheduledRestCall {
  const ScheduledRestCall({
    required this.targetEndAt,
    required this.workoutName,
  });

  final DateTime targetEndAt;
  final String workoutName;
}

class FakeRestTimerNotificationService implements RestTimerNotificationService {
  int initializeCalls = 0;
  int cancelCalls = 0;
  final List<ScheduledRestCall> scheduledCalls = <ScheduledRestCall>[];

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> scheduleRestEnd({
    required DateTime targetEndAt,
    required String workoutName,
  }) async {
    scheduledCalls.add(
      ScheduledRestCall(
        targetEndAt: targetEndAt,
        workoutName: workoutName,
      ),
    );
  }

  @override
  Future<void> cancelRestEnd() async {
    cancelCalls++;
  }
}

class FakeWakelockService implements WakelockService {
  final List<bool> calls = <bool>[];

  bool get isEnabled => calls.isNotEmpty && calls.last;

  @override
  Future<void> setEnabled(bool enabled) async {
    calls.add(enabled);
  }
}

void main() {
  group('TrainingPreferencesNotifier', () {
    test('valeurs par défaut activées et mutations immuables', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initial = container.read(trainingPreferencesProvider);
      expect(initial.keepScreenOn, isTrue);
      expect(initial.restAlertEnabled, isTrue);
      expect(initial.hapticFeedbackEnabled, isTrue);

      final notifier = container.read(trainingPreferencesProvider.notifier);
      notifier.setKeepScreenOn(false);
      notifier.setRestAlertEnabled(false);
      notifier.setHapticFeedbackEnabled(false);

      final updated = container.read(trainingPreferencesProvider);
      expect(updated.keepScreenOn, isFalse);
      expect(updated.restAlertEnabled, isFalse);
      expect(updated.hapticFeedbackEnabled, isFalse);
    });
  });

  group('ActiveWorkoutController — Minuteur par horodatage cible & Notifications', () {
    late AppDatabase db;
    late int benchId;
    late FakeRestTimerNotificationService fakeNotifications;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      fakeNotifications = FakeRestTimerNotificationService();
      benchId = (await (db.select(db.exercises)
                ..where((t) => t.slug.equals('developpe-couche-barre')))
              .getSingle())
          .id;
    });

    tearDown(() async {
      await db.close();
    });

    ProviderContainer createContainer() {
      return ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          restTimerNotificationServiceProvider.overrideWithValue(
            fakeNotifications,
          ),
        ],
      );
    }

    test(
      'calcule l’horodatage cible exact, planifie sur validation/démarrage, replanifie sur +15s/-15s et annule si dépassé/passé/terminé',
      () async {
        final container = createContainer();
        addTearDown(container.dispose);

        await container.read(activeWorkoutControllerProvider.future);
        final ctrl = container.read(activeWorkoutControllerProvider.notifier);

        final rawNow = DateTime.now();
        final baseNow = DateTime(
          rawNow.year,
          rawNow.month,
          rawNow.day,
          rawNow.hour,
          rawNow.minute,
          rawNow.second,
        ).add(const Duration(minutes: 1));
        await ctrl.startFreeWorkout(
          name: 'Push A — Force',
          startedAt: baseNow,
        );
        await ctrl.addExercise(benchId, initialSets: 1);

        final setId = container
            .read(activeWorkoutControllerProvider)
            .value!
            .exercises
            .first
            .sets
            .first
            .set
            .id;

        // 1. Validation d'une série avec repos de 90s -> target = baseNow + 90s
        await ctrl.toggleSetCompletion(
          setId,
          completedAt: baseNow,
          startRestSeconds: 90,
        );
        final expectedEnd1 = baseNow.add(const Duration(seconds: 90));
        expect(
          container
              .read(activeWorkoutControllerProvider)
              .value!
              .workout
              .restTimerEndAt,
          expectedEnd1,
        );
        expect(fakeNotifications.scheduledCalls.length, 1);
        expect(fakeNotifications.scheduledCalls.last.targetEndAt, expectedEnd1);
        expect(
          fakeNotifications.scheduledCalls.last.workoutName,
          'Push A — Force',
        );

        // 2. Ajustement +15s -> replanifie à baseNow + 105s
        await ctrl.adjustRestTimer(15, now: baseNow);
        final expectedEnd2 = expectedEnd1.add(const Duration(seconds: 15));
        expect(fakeNotifications.scheduledCalls.length, 2);
        expect(fakeNotifications.scheduledCalls.last.targetEndAt, expectedEnd2);

        // 3. Ajustement -15s -> replanifie à baseNow + 90s
        await ctrl.adjustRestTimer(-15, now: baseNow);
        expect(fakeNotifications.scheduledCalls.length, 3);
        expect(fakeNotifications.scheduledCalls.last.targetEndAt, expectedEnd1);

        // 4. Ajustement vers le passé (-120s) -> annule la notification
        await ctrl.adjustRestTimer(-120, now: baseNow);
        expect(fakeNotifications.scheduledCalls.length, 3);
        expect(fakeNotifications.cancelCalls, 1);

        // 5. Démarrage manuel via startRestTimer(60) -> planifie à baseNow + 60s
        await ctrl.startRestTimer(60, now: baseNow);
        expect(fakeNotifications.scheduledCalls.length, 4);
        expect(
          fakeNotifications.scheduledCalls.last.targetEndAt,
          baseNow.add(const Duration(seconds: 60)),
        );

        // 6. Passer le repos -> annule la notification et efface restTimerEndAt
        await ctrl.skipRestTimer();
        expect(fakeNotifications.cancelCalls, 2);
        expect(
          container
              .read(activeWorkoutControllerProvider)
              .value!
              .workout
              .restTimerEndAt,
          isNull,
        );

        // 7. Redémarre puis termine la séance -> annule la notification
        await ctrl.startRestTimer(45, now: baseNow);
        expect(fakeNotifications.scheduledCalls.length, 5);
        await ctrl.finishWorkout(
          completedAt: baseNow.add(const Duration(minutes: 30)),
        );
        expect(fakeNotifications.cancelCalls, 3);
      },
    );

    test('discardWorkout annule toute notification de repos planifiée', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(activeWorkoutControllerProvider.future);
      final ctrl = container.read(activeWorkoutControllerProvider.notifier);

      final now = DateTime.now();
      await ctrl.startFreeWorkout(name: 'Pull B', startedAt: now);
      await ctrl.startRestTimer(120, now: now);
      expect(fakeNotifications.scheduledCalls.length, 1);

      await ctrl.discardWorkout();
      expect(fakeNotifications.cancelCalls, 1);
    });

    test('respecte restAlertEnabled = false (aucune notification planifiée)', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      container
          .read(trainingPreferencesProvider.notifier)
          .setRestAlertEnabled(false);

      await container.read(activeWorkoutControllerProvider.future);
      final ctrl = container.read(activeWorkoutControllerProvider.notifier);

      final now = DateTime.now();
      await ctrl.startFreeWorkout(name: 'Jambes', startedAt: now);
      await ctrl.addExercise(benchId, initialSets: 1);
      final setId = container
          .read(activeWorkoutControllerProvider)
          .value!
          .exercises
          .first
          .sets
          .first
          .set
          .id;

      await ctrl.toggleSetCompletion(
        setId,
        completedAt: now,
        startRestSeconds: 90,
      );
      await ctrl.startRestTimer(60, now: now);
      await ctrl.adjustRestTimer(15, now: now);

      expect(fakeNotifications.scheduledCalls, isEmpty);
    });

    test('replanifie la notification au redémarrage si une séance récupérée a un repos futur', () async {
      final futureEnd = DateTime.now().add(const Duration(minutes: 2));
      await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Séance reprise',
              startedAt: DateTime.now().subtract(const Duration(minutes: 10)),
              restTimerEndAt: Value(futureEnd),
              restTimerDurationSeconds: const Value(120),
            ),
          );

      final container = createContainer();
      addTearDown(container.dispose);

      final recovered =
          await container.read(activeWorkoutControllerProvider.future);
      expect(recovered, isNotNull);
      expect(fakeNotifications.scheduledCalls.length, 1);
      expect(fakeNotifications.scheduledCalls.last.workoutName, 'Séance reprise');
      expect(
        fakeNotifications.scheduledCalls.last.targetEndAt
            .difference(futureEnd)
            .inSeconds
            .abs(),
        lessThanOrEqualTo(1),
      );
    });
  });

  group('ActiveWorkoutScreen — Wakelock & Retour haptique', () {
    testWidgets(
      'active le wakelock au montage (keepScreenOn = true), réagit au toggle et le désactive au dispose',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeWakelock = FakeWakelockService();
        final fakeNotifications = FakeRestTimerNotificationService();

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            wakelockServiceProvider.overrideWithValue(fakeWakelock),
            restTimerNotificationServiceProvider.overrideWithValue(
              fakeNotifications,
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const ActiveWorkoutScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Activé au montage (préférence par défaut = true)
        expect(fakeWakelock.calls, <bool>[true]);
        expect(fakeWakelock.isEnabled, isTrue);

        // Changement dynamique de préférence -> désactive le wakelock
        container
            .read(trainingPreferencesProvider.notifier)
            .setKeepScreenOn(false);
        await tester.pump();
        expect(fakeWakelock.calls, <bool>[true, false]);
        expect(fakeWakelock.isEnabled, isFalse);

        // Réactivation -> réactive le wakelock
        container
            .read(trainingPreferencesProvider.notifier)
            .setKeepScreenOn(true);
        await tester.pump();
        expect(fakeWakelock.calls, <bool>[true, false, true]);

        // Démontage de l'écran -> désactive systématiquement le wakelock
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pump();
        expect(fakeWakelock.calls, <bool>[true, false, true, false]);
        expect(fakeWakelock.isEnabled, isFalse);
      },
    );

    testWidgets(
      'n’active pas le wakelock au montage lorsque keepScreenOn = false',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeWakelock = FakeWakelockService();

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            wakelockServiceProvider.overrideWithValue(fakeWakelock),
          ],
        );
        addTearDown(container.dispose);
        container
            .read(trainingPreferencesProvider.notifier)
            .setKeepScreenOn(false);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const ActiveWorkoutScreen(),
            ),
          ),
        );
        await tester.pump();

        expect(fakeWakelock.calls, <bool>[false]);
        expect(fakeWakelock.isEnabled, isFalse);
      },
    );

    testWidgets(
      'déclenche un retour haptique léger à la validation d’une série lorsque hapticFeedbackEnabled = true',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeWakelock = FakeWakelockService();
        final fakeNotifications = FakeRestTimerNotificationService();

        final bench = await (db.select(db.exercises)
              ..where((t) => t.slug.equals('developpe-couche-barre')))
            .getSingle();

        final workoutId = await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Push A',
                startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: bench.id,
                setOrder: 0,
                weightKg: const Value(80.0),
                reps: const Value(8),
                isCompleted: const Value(false),
              ),
            );

        final hapticCalls = <dynamic>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall methodCall) async {
            if (methodCall.method == 'HapticFeedback.vibrate') {
              hapticCalls.add(methodCall.arguments);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            wakelockServiceProvider.overrideWithValue(fakeWakelock),
            restTimerNotificationServiceProvider.overrideWithValue(
              fakeNotifications,
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const ActiveWorkoutScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // 1. Validation de la série (false -> true) : déclenche lightImpact
        await tester.tap(find.byIcon(Icons.check).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(hapticCalls, <dynamic>['HapticFeedbackType.lightImpact']);

        // 2. Dévalidation (true -> false) : pas de nouveau retour haptique
        await tester.tap(find.byIcon(Icons.check).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(hapticCalls.length, 1);

        // 3. Désactivation de la préférence haptique puis re-validation -> aucun retour haptique
        container
            .read(trainingPreferencesProvider.notifier)
            .setHapticFeedbackEnabled(false);
        await tester.pump();
        await tester.tap(find.byIcon(Icons.check).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(hapticCalls.length, 1);
      },
    );
  });
}
