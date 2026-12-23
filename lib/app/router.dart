import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/active_workout/presentation/active_workout_screen.dart';
import '../features/analytics/presentation/body_tracking_screen.dart';
import '../features/backup_migration/presentation/profile_calendar_screen.dart';
import '../features/backup_migration/presentation/training_preferences_section.dart';
import '../features/exercises/presentation/exercises_catalog_screen.dart';
import '../features/routines/presentation/routine_editor_screen.dart';
import '../features/routines/presentation/routines_home_screen.dart';
import 'fonte_shell_scaffold.dart';

/// Routes nommées de l'application Fonte.
abstract final class FonteRoutes {
  static const String routines = '/seances';
  static const String exercises = '/exercices';
  static const String analytics = '/progres';
  static const String profile = '/profil';
  static const String activeWorkout = '/seance-active';
  static const String routineNew = '/routine/nouvelle';
  static String routineEdit(int routineId) => '/routine/$routineId';
}

/// Routeur déclaratif GoRouter exposé via Riverpod.
final goRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: FonteRoutes.routines,
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return FonteShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FonteRoutes.routines,
                builder: (context, state) => const RoutinesHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FonteRoutes.exercises,
                builder: (context, state) => const ExercisesCatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FonteRoutes.analytics,
                builder: (context, state) => const BodyTrackingScreen(
                  initialTab: ProgressTab.force,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FonteRoutes.profile,
                builder: (context, state) => const ProfileCalendarScreen(
                  preferencesSection: TrainingPreferencesSection(),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: FonteRoutes.activeWorkout,
        builder: (context, state) => const ActiveWorkoutScreen(),
      ),
      GoRoute(
        path: FonteRoutes.routineNew,
        builder: (context, state) => const RoutineEditorScreen(),
      ),
      GoRoute(
        path: '/routine/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          return RoutineEditorScreen(routineId: id);
        },
      ),
    ],
  );
});
