import 'package:du_talk_app/app/core/widgets/responsive_section_header.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/session/widgets/session_header.dart';
import 'package:du_talk_app/app/modules/settings/widgets/settings_section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrapWithWidth(double width, Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: child,
          ),
        ),
      ),
    );
  }

  group('ResponsiveSectionHeader', () {
    testWidgets('places trailing on the right at desktop width', (tester) async {
      await tester.pumpWidget(
        wrapWithWidth(
          640,
          const ResponsiveSectionHeader(
            title: Text('Recent Feedback'),
            subtitle: 'Review your latest performance.',
            trailing: SizedBox(
              key: Key('trailing_control'),
              width: 180,
              height: 36,
            ),
          ),
        ),
      );

      final titleBox = tester.getRect(find.text('Recent Feedback'));
      final subtitleBox =
          tester.getRect(find.text('Review your latest performance.'));
      final trailingBox =
          tester.getRect(find.byKey(const Key('trailing_control')));

      expect(trailingBox.left, greaterThan(titleBox.right));
      expect(trailingBox.top, lessThan(subtitleBox.bottom));
      expect(trailingBox.bottom, greaterThan(titleBox.top));
    });

    testWidgets('stacks trailing below title on narrow width', (tester) async {
      await tester.pumpWidget(
        wrapWithWidth(
          400,
          const ResponsiveSectionHeader(
            title: Text('Recent Feedback'),
            subtitle: 'Review your latest performance.',
            trailing: SizedBox(
              key: Key('trailing_control'),
              width: 180,
              height: 36,
            ),
          ),
        ),
      );

      final subtitleBox =
          tester.getRect(find.text('Review your latest performance.'));
      final trailingBox = tester.getRect(find.byKey(const Key('trailing_control')));

      expect(trailingBox.top, greaterThanOrEqualTo(subtitleBox.bottom));
    });
  });

  group('SettingsSectionHeader', () {
    testWidgets('places selector on the right at 600px desktop card width',
        (tester) async {
      await tester.pumpWidget(
        wrapWithWidth(
          600,
          const SettingsSectionHeader(
            title: 'Voice Recognition',
            subtitle: 'Choose voice recognition quality',
            trailing: SizedBox(
              key: Key('stt_tabs'),
              width: 190,
              height: 36,
            ),
          ),
        ),
      );

      final titleBox = tester.getRect(find.text('Voice Recognition'));
      final tabsBox = tester.getRect(find.byKey(const Key('stt_tabs')));

      expect(tabsBox.left, greaterThan(titleBox.right));
    });

    testWidgets('stacks selector below on compact width (< 480px)',
        (tester) async {
      await tester.pumpWidget(
        wrapWithWidth(
          420,
          const SettingsSectionHeader(
            title: 'AI Coach Voice',
            subtitle: 'Configure voice persona',
            trailing: SizedBox(
              key: Key('voice_tabs'),
              width: 200,
              height: 36,
            ),
          ),
        ),
      );

      final subtitleBox = tester.getRect(find.text('Configure voice persona'));
      final tabsBox = tester.getRect(find.byKey(const Key('voice_tabs')));

      expect(tabsBox.top, greaterThanOrEqualTo(subtitleBox.bottom));
    });
  });

  group('SessionHeader', () {
    testWidgets(
        'places module switcher on the right at 676px and triggers callback',
        (tester) async {
      PracticeModule? selected;

      await tester.pumpWidget(
        wrapWithWidth(
          676,
          SessionHeader(
            selectedModule: PracticeModule.mockInterview,
            onSelectModule: (m) => selected = m,
          ),
        ),
      );

      final titleBox = tester.getRect(find.text('Start Practice Session'));
      final switcherBox = tester.getRect(find.text('English Conversation'));

      expect(switcherBox.left, greaterThan(titleBox.right));

      await tester.tap(find.text('English Conversation'));
      await tester.pump();
      expect(selected, PracticeModule.englishConversation);
    });

    testWidgets('stacks module switcher below on narrow width (< 560px)',
        (tester) async {
      await tester.pumpWidget(
        wrapWithWidth(
          480,
          SessionHeader(
            selectedModule: PracticeModule.mockInterview,
            onSelectModule: (_) {},
          ),
        ),
      );

      final subtitleBox = tester.getRect(
        find.text(
          'Choose your practice mode and personalize your AI learning session.',
        ),
      );
      final switcherBox = tester.getRect(find.text('Mock Interview'));

      expect(switcherBox.top, greaterThanOrEqualTo(subtitleBox.bottom));
    });
  });
}
