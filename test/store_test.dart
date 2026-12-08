import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/data/book_repository.dart';
import 'package:load_margin/data/book_store.dart';
import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/float.dart';
import 'package:load_margin/domain/money.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  BookStore memoryStore() =>
      BookStore(BookRepository.unavailable(), clock: () => wed);

  test('a sale is frozen at the rate of the day', () async {
    final store = memoryStore();
    await store.startWith(Currency.php);
    final p = store.book.products.first;
    await store.saveProduct(
      id: p.id,
      name: p.name,
      walletId: p.walletId,
      category: p.category,
      commissionBps: 500,
      markupMinor: 100,
      denominations: p.denominations,
    );
    final s = await store.logSale(
      productId: p.id,
      faceMinor: 1500,
      priceMinor: 1600,
    );
    expect(s!.at, wed);
    expect(s.commissionMinor, 75);
    expect(s.profitMinor, 175);

    await store.saveProduct(
      id: p.id,
      name: p.name,
      walletId: p.walletId,
      category: p.category,
      commissionBps: 200,
      markupMinor: 0,
      denominations: const [],
    );
    expect(store.book.sales.single.profitMinor, 175);
    expect(store.saveError, isNotNull, reason: 'no storage was given');
  });

  test('invalid input never reaches the book', () async {
    final store = memoryStore();
    await store.startWith(Currency.inr);
    final id = store.book.products.first.id;
    expect(
      await store.logSale(productId: id, faceMinor: 0, priceMinor: 0),
      isNull,
    );
    expect(
      await store.logSale(productId: 'x', faceMinor: 100, priceMinor: 100),
      isNull,
    );
    expect(
      await store.logSale(productId: id, faceMinor: 100, priceMinor: null),
      isNull,
    );
    final w = store.book.wallets.first.id;
    expect(
      await store.addMove(walletId: w, kind: MoveKind.topUp, amountMinor: -5),
      isNull,
    );
    expect(
      await store.addMove(walletId: w, kind: MoveKind.topUp, amountMinor: 0),
      isNull,
    );
    expect(
      await store.addMove(walletId: 'x', kind: MoveKind.topUp, amountMinor: 5),
      isNull,
    );
    expect(
      await store.saveProduct(
        name: 'X',
        walletId: w,
        category: ProductCategory.other,
        commissionBps: 10001,
        markupMinor: 0,
        denominations: const [],
      ),
      isNull,
    );
    expect(store.book.sales, isEmpty);
    expect(store.book.moves, isEmpty);
  });

  test('top-up, void, reconcile', () async {
    final store = memoryStore();
    await store.startWith(Currency.php);
    final w = store.book.wallets.first.id;
    final p = store.book.products.first.id; // 0% rate, no markup
    await store.addMove(
      walletId: w,
      kind: MoveKind.topUp,
      amountMinor: 100000,
      cashMinor: 100000,
    );
    final s = await store.logSale(
      productId: p,
      faceMinor: 5000,
      priceMinor: 5200,
    );
    expect(walletBalance(store.book, w), 95000);
    await store.setVoided(s!.id, true);
    expect(walletBalance(store.book, w), 100000);
    await store.setVoided(s.id, false);

    expect(await store.reconcile(w, 95000), 0);
    expect(await store.reconcile(w, 94000), -1000);
    expect(walletBalance(store.book, w), 94000);
    expect(store.book.moves.last.note, contains('₱940'));
  });

  test('saved book reopens from storage', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = BookStore(BookRepository(prefs), clock: () => wed);
    await store.startWith(Currency.php);
    await store.setShopName('  Tindahan ni Joy ');
    await store.logSale(
      productId: store.book.products.first.id,
      faceMinor: 2000,
      priceMinor: 2200,
    );
    expect(store.saveError, isNull);

    final reopened = BookRepository(prefs).load();
    expect(reopened.shopName, 'Tindahan ni Joy');
    expect(reopened.sales.single.priceMinor, 2200);

    await prefs.setString(BookRepository.storageKey, '{broken');
    expect(BookRepository(prefs).load().isSetUp, isFalse);

    await store.deleteEverything();
    expect(store.book.isSetUp, isFalse);
    expect(prefs.getString(BookRepository.storageKey), isNull);
  });

  test('wallets and products in use are kept', () async {
    final store = memoryStore();
    await store.startWith(Currency.php);
    final p = store.book.products.first;
    expect(await store.deleteWallet(p.walletId), isFalse);
    await store.logSale(productId: p.id, faceMinor: 1000, priceMinor: 1000);
    expect(await store.deleteProduct(p.id), isFalse);
    expect(await store.deleteProduct(store.book.products.last.id), isTrue);
  });
}
