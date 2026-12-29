import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xp_track/app.dart';
import 'package:xp_track/core/config.dart';
import 'package:xp_track/data/models/models.dart';
import 'package:xp_track/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dropdown sign-in, add expense, and see it on the list', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const HearthApp(),
    ));

    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Hearth').evaluate().isNotEmpty ||
          find.text('Hello, Keval').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.text('Hearth'), findsOneWidget);
    expect(find.text('Who are you?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), AppConfig.householdPin);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hello, Keval'), findsOneWidget);
    expect(find.text('Settle'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.text('Hello, Keval')));
    final ledger = container.read(ledgerProvider);
    await ledger.saveExpense(
      amount: 420,
      categoryId: ledger.rootCategories.firstWhere((c) => c.name == 'Food / Dining Out').id,
      description: 'Evening chai and snacks',
      date: DateTime.now(),
      type: ExpenseType.oneTime,
      paidBy: ledger.currentUser!.id,
      splitType: SplitType.payerOnly,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Expenses'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Evening chai and snacks'), findsOneWidget);
  });
}
