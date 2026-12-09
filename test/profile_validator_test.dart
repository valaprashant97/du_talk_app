import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/utils/profile_validator.dart';
import 'package:du_talk_app/app/modules/splash/controllers/splash_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/routes/app_routes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('ProfileValidator & Initials Tests', () {
    test('Validates required and optional fields accurately', () {
      expect(ProfileValidator.validateFullName(''), isNotNull);
      expect(ProfileValidator.validateFullName('J'), isNotNull);
      expect(ProfileValidator.validateFullName('Jane Doe'), isNull);

      expect(ProfileValidator.validateEmail(''), isNotNull);
      expect(ProfileValidator.validateEmail('invalid-email'), isNotNull);
      expect(ProfileValidator.validateEmail('student@darshan.ac.in'), isNull);

      // Phone is optional
      expect(ProfileValidator.validatePhoneNumber(''), isNull);
      expect(ProfileValidator.validatePhoneNumber(null), isNull);
      expect(ProfileValidator.validatePhoneNumber('123'), isNotNull);
      expect(ProfileValidator.validatePhoneNumber('+1234567890'), isNull);

      expect(ProfileValidator.validateProgramme(''), isNotNull);
      expect(ProfileValidator.validateProgramme('B.Tech CSE'), isNull);

      expect(ProfileValidator.validateSemester(''), isNotNull);
      expect(ProfileValidator.validateSemester('6'), isNull);

      expect(ProfileValidator.validateBatch(''), isNotNull);
      expect(ProfileValidator.validateBatch('2022-2026'), isNull);

      expect(ProfileValidator.validateEnrollmentNo(''), isNotNull);
      expect(ProfileValidator.validateEnrollmentNo('24010101001'), isNull);

      expect(ProfileValidator.validateRollNo(''), isNotNull);
      expect(ProfileValidator.validateRollNo('42'), isNull);
    });

    test('Generates profile initials from first and last word', () {
      expect(ProfileValidator.getInitials('John Doe'), equals('JD'));
      expect(ProfileValidator.getInitials('John Robert Doe'), equals('JD'));
      expect(ProfileValidator.getInitials('   Alice   Wonderland   '), equals('AW'));
      expect(ProfileValidator.getInitials('Prince'), equals('PR'));
      expect(ProfileValidator.getInitials('P'), equals('P'));
    });
  });

  group('SplashController Direct-to-Home Navigation Tests', () {
    test('SplashController navigates directly to Home without onboarding', () async {
      final splashCtrl = SplashController();
      final route = await splashCtrl.navigateToHome();
      expect(route, equals(AppRoutes.home));
      expect(
        AppPages.routes.any((r) => r.name == '/onboarding'),
        isFalse,
      );
      splashCtrl.onClose();
    });
  });
}
