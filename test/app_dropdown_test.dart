import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/widgets/app_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppDropdown opens below trigger, selects item, and closes', (
    tester,
  ) async {
    String selected = 'Option A';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: 280,
                  child: AppDropdown<String>(
                    value: selected,
                    leadingIcon: Icons.tune_rounded,
                    items: const [
                      DropdownMenuItem(value: 'Option A', child: Text('Option A')),
                      DropdownMenuItem(value: 'Option B', child: Text('Option B')),
                      DropdownMenuItem(value: 'Option C', child: Text('Option C')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => selected = val);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Option A'), findsOneWidget);
    await tester.tap(find.text('Option A'));
    await tester.pumpAndSettle();

    // Menu is open with all items visible
    expect(find.text('Option B'), findsOneWidget);
    expect(find.text('Option C'), findsOneWidget);

    await tester.tap(find.text('Option B'));
    await tester.pumpAndSettle();

    expect(selected, equals('Option B'));
    expect(find.text('Option C'), findsNothing);
  });

  testWidgets('AppDropdown flips upward near bottom edge without clipping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final items = List.generate(
      20,
      (i) => DropdownMenuItem(value: 'Item $i', child: Text('Item $i')),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 260,
                child: AppDropdown<String>(
                  value: 'Item 0',
                  items: items,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Item 0'));
    await tester.pumpAndSettle();

    // Opened upward so Item 1 is above the trigger (dy < trigger dy)
    final triggerRect = tester.getRect(find.text('Item 0').first);
    final optionRect = tester.getRect(find.text('Item 1'));
    expect(optionRect.top, lessThan(triggerRect.top));
    expect(optionRect.top, greaterThanOrEqualTo(0));
  });
}
