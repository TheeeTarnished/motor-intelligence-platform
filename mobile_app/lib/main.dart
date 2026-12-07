import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'providers/app_providers.dart';
import 'ui/app_screens.dart';
import 'data/auth_repository.dart';
import 'ui/auth/forgot_password_screen.dart';
import 'ui/auth/login_screen.dart';
import 'ui/auth/register_screen.dart';
import 'ui/auth/verify_code_screen.dart';
import 'ui/component_screens.dart';
import 'ui/diagnostic_screens.dart';
import 'ui/maintenance_screens.dart';
import 'trip/trip_models.dart';
import 'ui/motor_dashboard.dart';
import 'ui/trip_screens.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeDateFormatting('id_ID');
  } catch (_) {}
  runApp(const ProviderScope(child: MotorIntelligenceApp()));
}

const _publicRoutes = {
  '/login',
  '/register',
  '/verify-code',
  '/forgot-password',
};

/// Lets "Tadi pakai motor apa?" pop up over whatever screen is open when a trip ends.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/loading',
    routes: [
      GoRoute(
        path: '/loading',
        builder: (context, state) => const SessionLoadingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-code',
        // The challenge only lives in memory; without it (e.g. after a
        // restart) the user starts again from the login form.
        redirect: (context, state) =>
            state.extra is CodeChallenge ? null : '/login',
        builder: (context, state) =>
            VerifyCodeScreen(challenge: state.extra! as CodeChallenge),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => ForgotPasswordScreen(
          initialEmail: state.extra is String ? state.extra! as String : null,
        ),
      ),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/motorcycles',
        builder: (context, state) => const MotorcyclesScreen(),
      ),
      GoRoute(
        path: '/motorcycles/new',
        builder: (context, state) => const MotorcycleFormScreen(),
      ),
      GoRoute(
        path: '/motorcycles/:id',
        builder: (context, state) =>
            MotorcycleDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/edit',
        builder: (context, state) =>
            MotorcycleFormScreen(id: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/motorcycles/:id/odometer',
        builder: (context, state) =>
            OdometerScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/maintenance',
        builder: (context, state) => MaintenanceScreen(
          id: state.pathParameters['id']!,
          initialComponentId: state.uri.queryParameters['component'],
          initialType: state.uri.queryParameters['type'],
        ),
      ),
      GoRoute(
        path: '/motorcycles/:id/schedule',
        builder: (context, state) =>
            ServiceScheduleScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/components',
        builder: (context, state) =>
            ComponentsScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/components/:componentId',
        builder: (context, state) => ComponentDetailScreen(
          motorcycleId: state.pathParameters['id']!,
          componentId: state.pathParameters['componentId']!,
        ),
      ),
      GoRoute(
        path: '/motorcycles/:id/components/:componentId/history',
        builder: (context, state) => ComponentHistoryScreen(
          motorcycleId: state.pathParameters['id']!,
          componentId: state.pathParameters['componentId']!,
        ),
      ),
      GoRoute(
        path: '/motorcycles/:id/service/new',
        builder: (context, state) => RecordServiceScreen(
          motorcycleId: state.pathParameters['id']!,
          componentId: state.uri.queryParameters['component'],
          task: state.uri.queryParameters['task'],
        ),
      ),
      GoRoute(
        path: '/motorcycles/:id/checklist',
        builder: (context, state) =>
            WeeklyChecklistScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/costs',
        builder: (context, state) =>
            CostScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/share',
        builder: (context, state) =>
            ShareHistoryScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/motorcycles/:id/records/:recordId/photos',
        builder: (context, state) => RecordPhotosScreen(
          motorcycleId: state.pathParameters['id']!,
          recordId: state.pathParameters['recordId']!,
        ),
      ),
      GoRoute(
        path: '/trips',
        builder: (context, state) => TripHistoryScreen(motorcycleId: state.uri.queryParameters['motorcycle']),
      ),
      GoRoute(path: '/trips/home', builder: (context, state) => const TripHomeScreen()),
      GoRoute(
        path: '/trips/detail',
        redirect: (context, state) => state.extra is TripRecord ? null : '/trips',
        builder: (context, state) => TripDetailScreen(trip: state.extra! as TripRecord),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/diagnostics',
        builder: (context, state) => const DiagnosticStartScreen(),
      ),
      GoRoute(
        path: '/diagnostics/interview/:component',
        builder: (context, state) {
          final args = state.extra! as DiagnosticRouteArgs;
          return DiagnosticInterviewScreen(args: args);
        },
      ),
      GoRoute(
        path: '/diagnostics/:id/result',
        builder: (context, state) =>
            DiagnosticResultScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/diagnostics/history',
        builder: (context, state) => const DiagnosticHistoryScreen(),
      ),
    ],
  );
  ref.listen(authProvider, (previous, next) {
    if (next.isLoading) return;
    final signedIn = next.whenOrNull(data: (user) => user != null) ?? false;
    final location = router.state.matchedLocation;
    // Handle data, null, and error states alike: a failed session restore must
    // land on the sign-in screen instead of spinning forever on /loading.
    // Sign-in screens are public: signed-out users may stay there (a failed
    // sign-in must not bounce the user off the form).
    if (!signedIn) {
      if (!_publicRoutes.contains(location)) router.go('/login');
    } else if (_publicRoutes.contains(location) || location == '/loading') {
      router.go('/home');
    }
  });
  return router;
});

class MotorIntelligenceApp extends ConsumerWidget {
  const MotorIntelligenceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Motor Cerdas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'PlusJakartaSans',
        colorScheme: ColorScheme.fromSeed(seedColor: AppPalette.primary),
        scaffoldBackgroundColor: AppPalette.background,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE3E8E6)),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      routerConfig: router,
      builder: (context, child) => TripAskListener(navigatorKey: rootNavigatorKey, child: child ?? const SizedBox.shrink()),
    );
  }
}
