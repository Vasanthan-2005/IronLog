import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/features/activities/activity_detail_screen.dart';
import 'package:ironlog/features/activities/activity_form_screen.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_progress_screen.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/widgets/workout_calendar_widget.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/features/auth/forgot_password_screen.dart';
import 'package:ironlog/features/auth/login_screen.dart';
import 'package:ironlog/features/exercises/custom_exercise_form_screen.dart';
import 'package:ironlog/features/exercises/exercise_detail_screen.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:ironlog/features/history/edit_completed_workout_screen.dart';
import 'package:ironlog/features/history/history_screen.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/measurements/measurements_screen.dart';
import 'package:ironlog/features/measurements/progress_photos_screen.dart';
import 'package:ironlog/features/nutrition/enter_food_screen.dart';
import 'package:ironlog/features/nutrition/food_photo_analysis_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/onboarding/main_shell_screen.dart';
import 'package:ironlog/features/onboarding/onboarding_screen.dart';
import 'package:ironlog/features/onboarding/profile_setup_screen.dart';
import 'package:ironlog/features/onboarding/splash_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/features/routines/routine_builder_screen.dart';
import 'package:ironlog/features/routines/routine_detail_screen.dart';
import 'package:ironlog/features/routines/workouts_routines_screen.dart';
import 'package:ironlog/features/settings/settings_backup_screen.dart';
import 'package:ironlog/features/splits/workout_splits_screen.dart';
import 'package:ironlog/features/statistics/advanced_statistics_screens.dart';
import 'package:ironlog/features/statistics/statistics_screen.dart';
import 'package:ironlog/features/utilities/utilities_screens.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';
import 'package:ironlog/features/workouts/workout_summary_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// The day an activity is logged for (`?date=YYYY-MM-DD`); null means today.
DateTime? _pastDay(GoRouterState state) {
  final date = DateTime.tryParse(state.uri.queryParameters['date'] ?? '');
  return date == null || date.isAfter(DateTime.now()) ? null : date;
}

GoRouter createIronLogRouter({
  String initialLocation = '/splash',
  CloudAuthSyncService? authService,
  bool enforceAuth = false,
}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: authService?.authStatusListenable,
    redirect: (!enforceAuth || authService == null)
        ? null
        : (context, state) async {
            final loc = state.matchedLocation;
            final isPublic = loc == '/splash' ||
                loc == '/login' ||
                loc == '/forgot-password';
            final hasSession = authService.authStatusListenable.value ??
                await authService.ensureSessionStatusLoaded();
            if (!hasSession && !isPublic) {
              return '/login';
            }
            if (hasSession && loc == '/login') {
              return '/home';
            }
            return null;
          },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/profile-setup',
        builder: (_, _) => const ProfileSetupScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/workouts',
                builder: (_, _) => const WorkoutsRoutinesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (_, _) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/statistics',
                builder: (_, _) => const StatisticsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/exercises',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ExerciseLibraryScreen(),
      ),
      GoRoute(
        path: '/exercises/create',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const CustomExerciseFormScreen(),
      ),
      GoRoute(
        path: '/exercises/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            ExerciseDetailScreen(exerciseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/exercises/:id/edit',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            CustomExerciseFormScreen(exerciseId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/routines/create',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const RoutineBuilderScreen(),
      ),
      GoRoute(
        path: '/splits',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const WorkoutSplitsScreen(),
      ),
      GoRoute(
        path: '/routines/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            RoutineDetailScreen(routineId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/routines/:id/edit',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            RoutineBuilderScreen(routineId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/workout/active',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ActiveWorkoutScreen(),
      ),
      GoRoute(
        path: '/workout/summary',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) {
          final summary = state.extra! as WorkoutSummaryResult;
          return WorkoutSummaryScreen(summary: summary);
        },
      ),
      GoRoute(
        path: '/history/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            WorkoutDetailScreen(workoutId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/history/:id/edit',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            EditCompletedWorkoutScreen(workoutId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/measurements',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const MeasurementsScreen(),
      ),
      GoRoute(
        path: '/measurements/photos',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ProgressPhotosScreen(),
      ),
      GoRoute(
        path: '/activities/log',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => ActivityPickerScreen(initialDate: _pastDay(state)),
      ),
      GoRoute(
        path: '/activities/log/:type',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => switch (ActivityType.byId(state.pathParameters['type']!)) {
          final type? => ActivityFormScreen(
            type: type,
            name: state.uri.queryParameters['name'] ?? '',
            date: _pastDay(state),
          ),
          null => ActivityPickerScreen(initialDate: _pastDay(state)),
        },
      ),
      GoRoute(
        path: '/activities/progress',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => ActivityProgressScreen.fromQuery(state.uri.queryParameters),
      ),
      GoRoute(
        path: '/activities/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => ActivityDetailScreen(activityId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/calendar',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const GymCalendarScreen(),
      ),
      GoRoute(
        path: '/utilities/warmup',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const WarmupCalculatorScreen(),
      ),
      GoRoute(
        path: '/nutrition',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const NutritionDashboardScreen(),
      ),
      GoRoute(
        path: '/nutrition/enter',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) {
          final extra = state.extra is Map ? state.extra as Map : const {};
          final dateKey =
              extra['dateKey'] as String? ?? nutritionDateKey(DateTime.now());
          final meal = extra['meal'] is MealCategory
              ? extra['meal'] as MealCategory
              : MealCategory.lunch;
          final existingEntry = extra['existingEntry'] is FoodEntryEntity
              ? extra['existingEntry'] as FoodEntryEntity
              : null;
          final initialAiMode = extra['initialAiMode'] == true;
          return EnterFoodScreen(
            dateKey: dateKey,
            initialMeal: meal,
            existingEntry: existingEntry,
            initialAiMode: initialAiMode,
          );
        },
      ),
      GoRoute(
        path: '/nutrition/scan',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) {
          final extra = state.extra is Map ? state.extra as Map : const {};
          final dateKey =
              extra['dateKey'] as String? ?? nutritionDateKey(DateTime.now());
          final meal = extra['meal'] is MealCategory
              ? extra['meal'] as MealCategory
              : MealCategory.lunch;
          return FoodPhotoAnalysisScreen(dateKey: dateKey, initialMeal: meal);
        },
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/category/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            SettingsCategoryScreen(categoryId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/settings/backup',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const BackupScreen(),
      ),
      GoRoute(
        path: '/statistics/sets-per-muscle',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const SetCountMuscleScreen(),
      ),
      GoRoute(
        path: '/statistics/muscle-chart',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const MuscleDistributionChartScreen(),
      ),
      GoRoute(
        path: '/statistics/muscle-body',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const MuscleDistributionBodyScreen(),
      ),
      GoRoute(
        path: '/statistics/main-exercises',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const MainExercisesScreen(),
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final authService = ref.read(cloudAuthSyncServiceProvider);
  final router = createIronLogRouter(
    authService: authService,
    enforceAuth: true,
  );
  ref.onDispose(router.dispose);
  return router;
});
