import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';

void main() {
  testWidgets(
    'silver buy/sell fills weight+rate without blank ErrorWidget',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConfirmedQuickAddSheet(
              people: [AppPerson(id: 'p1', name: 'علی')],
              initialOperation: 'خرید',
              initialAsset: 'نقره',
              initialPersonId: 'p1',
              onSave: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Expand pricing if collapsed; enter amount then rate.
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      await tester.enterText(fields.at(0), '۱۰');
      await tester.pump();
      await tester.enterText(fields.at(1), '۱۰۰۰۰۰');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.textContaining('مبلغ کل'), findsOneWidget);
    },
  );
}
