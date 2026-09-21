import 'package:get/get.dart';
import '../bindings/app_bindings.dart';
import '../middleware/auth_middleware.dart';
import '../middleware/route_log_middleware.dart';
import '../screens/home_screen.dart';
import '../screens/interview_session_screen.dart';
import '../screens/profile.dart';
import '../screens/progress.dart';
import '../screens/session.dart';
import '../screens/settings.dart';
import '../screens/splash_screen.dart';
import 'app_routes.dart';

class AppPages {
  AppPages._();

  static const initial = AppRoutes.splash;

  static final List<GetPage> routes = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
      middlewares: [
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeScreen(),
      binding: HomeBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 300),
    ),
    GetPage(
      name: AppRoutes.sessions,
      page: () => const SessionScreen(),
      binding: SessionBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.progress,
      page: () => const ProgressScreen(),
      binding: ProgressBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.profile,
      page: () => const ProfileScreen(),
      binding: ProfileBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.settings,
      page: () => const SettingsScreen(),
      binding: SettingsBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.interviewSession,
      page: () => const InterviewSessionScreen(),
      binding: HomeBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 250),
    ),
  ];
}
