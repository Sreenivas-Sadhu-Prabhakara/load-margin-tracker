import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/data/book_repository.dart';
import 'package:load_margin/data/book_store.dart';
import 'package:load_margin/domain/float.dart';
import 'package:load_margin/main.dart';

import 'fixtures.dart';

/// The real widget tree over a book held in memory.
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable(), clock: () => wed);
  await tester.pumpWidget(LoadMarginApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('first run, set a rate, log a sale, see the profit', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    expect(find.text('Where is your shop?'), findsOneWidget);
    await tester.tap(find.text('Philippines — pesos (₱)'));
    await tester.pumpAndSettle();

    expect(find.text('Profit from load today'), findsOneWidget);
    expect(find.textContaining('No commission rate yet'), findsOneWidget);

    // Setup: Globe / TM at 5% with a ₱1 markup.
    await tester.tap(find.text('Setup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Globe / TM'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('product-rate')), '5');
    await tester.enterText(find.byKey(const Key('product-markup')), '1');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5% commission'), findsOneWidget);

    // Log a ₱15 Globe load from the quick chip.
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log a sale'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, '₱15'));
    await tester.pumpAndSettle();
    expect(find.text('Profit on this load'), findsOneWidget);
    expect(find.textContaining('Commission ₱0.75 + markup ₱1'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save sale'));
    await tester.pumpAndSettle();

    expect(store.book.sales.single.priceMinor, 1600);
    expect(store.book.sales.single.profitMinor, 175);
    expect(find.text('₱1.75'), findsWidgets);
    final wallet = store.book.wallets.first;
    expect(walletBalance(store.book, wallet.id), -1425);
  });

  testWidgets('save is disabled until the sale is complete', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('India — rupees (₹)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log a sale'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save sale');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('face')), '199');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.enterText(find.byKey(const Key('price')), 'abc');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(find.text('Enter what the customer paid.'), findsOneWidget);
    expect(store.book.sales, isEmpty);
  });

  testWidgets('match the wallet to the app, then see float', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('Philippines — pesos (₱)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Float'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Match to app').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('match-amount')), '1500');
    await tester.tap(find.widgetWithText(FilledButton, 'Match'));
    await tester.pumpAndSettle();
    expect(walletBalance(store.book, store.book.wallets.first.id), 150000);
    expect(find.text('₱1,500'), findsOneWidget);

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Does load pay?'), findsOneWidget);
    expect(find.text('By network'), findsOneWidget);
  });
}
