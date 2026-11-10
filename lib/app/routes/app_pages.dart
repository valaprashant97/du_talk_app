import 'package:get/get.dart';
import '../middleware/auth_middleware.dart';
import '../middleware/route_log_middleware.dart';
import '../modules/home/bindings/home_binding.dart';
import '../modules/home/views/home_view.dart';
import '../modules/interview_session/bindings/interview_session_binding.dart';
import '../modules/interview_session/views/interview_session_view.dart';
import '../modules/profile/bindings/profile_binding.dart';
import '../modules/profile/views/profile_view.dart';
import '../modules/progress/bindings/progress_binding.dart';
import '../modules/progress/views/progress_view.dart';
import '../modules/session/bindings/session_binding.dart';
import '../modules/session/views/session_view.dart';
import '../modules/settings/bindings/settings_binding.dart';
import '../modules/settings/views/settings_view.dart';
import '../modules/review_feedback/bindings/review_feedback_binding.dart';
import '../modules/review_feedback/views/review_feedback_view.dart';
import '../modules/onboarding/bindings/onboarding_binding.dart';
import '../modules/onboarding/views/onboarding_view.dart';
import '../modules/splash/bindings/splash_binding.dart';
import '../modules/splash/views/splash_view.dart';
import 'app_routes.dart';

class AppPages {
  AppPages._();

  static const initial = AppRoutes.splash;

  static final List<GetPage> routes = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashView(),
      binding: SplashBinding(),
      middlewares: [
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.onboarding,
      page: () => const OnboardingView(),
      binding: OnboardingBinding(),
      middlewares: [
        RouteLogMiddleware(),
      ],
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 300),
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeView(),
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
      page: () => const SessionView(),
      binding: SessionBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.progress,
      page: () => const ProgressView(),
      binding: ProgressBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.profile,
      page: () => const ProfileView(),
      binding: ProfileBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.settings,
      page: () => const SettingsView(),
      binding: SettingsBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
    ),
    GetPage(
      name: AppRoutes.interviewSession,
      page: () => const InterviewSessionView(),
      binding: InterviewSessionBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 250),
    ),
    GetPage(
      name: AppRoutes.reviewFeedback,
      page: () => const ReviewFeedbackView(),
      binding: ReviewFeedbackBinding(),
      middlewares: [
        AuthMiddleware(),
        RouteLogMiddleware(),
      ],
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 250),
    ),
  ];
}
