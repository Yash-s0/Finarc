import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finarc/core/theme/app_layout.dart';
import 'package:finarc/features/pending/presentation/pending_success_screen.dart';
import 'package:finarc/shared/widgets/finarc/finarc_widgets.dart';

import 'support/layout_audit.dart';

void main() {
  setUpAll(loadAppFonts);

  group('every screen fits on a', () {
    for (final spec in const [
      ScreenSpec('small phone', Size(320, 568)),
      ScreenSpec('common phone', Size(360, 800)),
      ScreenSpec('common phone', Size(360, 800), textScale: 1.3),
      ScreenSpec('large phone', Size(430, 932)),
      ScreenSpec('phone on its side', Size(800, 360)),
      ScreenSpec('tablet', Size(800, 1280)),
    ]) {
      testWidgets('$spec', (tester) async {
        expect(await auditLayout(tester, spec), isEmpty);
      });
    }
  });

  testWidgets('wide screens centre the phone layout', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 800);
    // A camera cutout on the left, as on a phone held sideways.
    tester.view.padding = const FakeViewPadding(left: 40);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: FinarcScaffold(body: SizedBox.expand(key: Key('body'))),
      ),
    );
    final body = tester.getRect(find.byKey(const Key('body')));
    expect(body.width, AppLayout.maxContentWidth);
    expect(body.center.dx, 500);

    tester.view.physicalSize = const Size(360, 800);
    await tester.pump();
    // Now the cutout does overlap the content, so it has to make room.
    expect(
      tester.getRect(find.byKey(const Key('body'))),
      const Rect.fromLTRB(40, 0, 360, 800),
    );
  });

  testWidgets('summary values line up on the right', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PendingSuccessScreen()));
    expect(
      tester.getTopRight(find.text('Saved to Expenses')).dx,
      tester.getTopRight(find.text('Review remaining pending items')).dx,
    );
  });

  group('the payment source field', () {
    Future<String> selectedText(
      WidgetTester tester,
      String label,
      double width,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(
              textTheme: const TextTheme(
                bodyLarge: TextStyle(fontFamily: 'Inter', fontSize: 15),
              ),
            ),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: FinarcSourceDropdown<int>(
                    label: 'Bank account',
                    placeholder: 'Select',
                    value: 1,
                    onChanged: (_) {},
                    options: [
                      FinarcSourceDropdownOption(value: 1, label: label),
                      const FinarcSourceDropdownOption(value: 2, label: 'B'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text;
    }

    const label = 'Primary Salary Account • ₹1,23,84,250.75';

    testWidgets('shortens the name and never the balance', (tester) async {
      expect(await selectedText(tester, label, 500), label);
      expect(
        await selectedText(tester, label, 304),
        allOf(startsWith('Prim'), endsWith('… • ₹1,23,84,250.75')),
      );
      expect(
        await selectedText(tester, 'Salary • ₹1,23,84,250.75', 200),
        'Salary',
      );
      expect(
        await selectedText(tester, label, 200),
        allOf(startsWith('Prim'), endsWith('…')),
      );
    });

    testWidgets('follows a changed balance', (tester) async {
      await selectedText(tester, 'Salary • ₹900.00', 304);
      expect(
        await selectedText(tester, 'Salary • ₹800.00', 304),
        'Salary • ₹800.00',
      );
    });
  });
}
