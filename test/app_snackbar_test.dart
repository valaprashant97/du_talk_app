import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/widgets/app_snackbar.dart';

void main() {
  group('AppSnackbar & Theme Tests', () {
    test('lightTheme and darkTheme define identical minimalist rectangular charcoal SnackBarThemeData', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        final sbTheme = theme.snackBarTheme;
        expect(sbTheme.backgroundColor, equals(const Color(0xFF323232)));
        expect(sbTheme.behavior, equals(SnackBarBehavior.fixed));
        expect(sbTheme.elevation, equals(0));
        expect(
          sbTheme.shape,
          equals(const RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
        );
        expect(sbTheme.contentTextStyle?.color, equals(Colors.white));
      }
    });

    testWidgets('AppSnackbar renders full-width rectangular bottom charcoal bar with white text and no icons/shadows', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => AppSnackbar.show(
                    'Academic profile updated successfully.',
                    context: context,
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, equals(const Color(0xFF323232)));
      expect(snackBar.behavior, equals(SnackBarBehavior.fixed));
      expect(snackBar.elevation, equals(0));
      expect(
        snackBar.shape,
        equals(const RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
      );
      expect(find.text('Academic profile updated successfully.'), findsOneWidget);
      expect(find.byType(Icon), findsNothing);

      final rect = tester.getRect(find.byType(SnackBar));
      expect(rect.width, equals(1280));
      expect(rect.bottom, equals(800));
    });

    testWidgets('AppSnackbar prevents multiple snackbars from overlapping', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => AppSnackbar.show('First message', context: context),
                      child: const Text('First'),
                    ),
                    ElevatedButton(
                      onPressed: () => AppSnackbar.show('Second message', context: context),
                      child: const Text('Second'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('First'));
      await tester.pump();
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();

      expect(find.text('First message'), findsNothing);
      expect(find.text('Second message'), findsOneWidget);
    });
  });
}
