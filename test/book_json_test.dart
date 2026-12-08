import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/money.dart';

import 'fixtures.dart';

void main() {
  Book full() => baseBook()
      .copyWith(shopName: 'Aling Nena Store')
      .withSale(sale(globe, eload, 1500, at: wed))
      .withSale(sale(jio, rebateWallet, 19900, at: wed, voided: true))
      .withMove(
        move(discountWallet, MoveKind.topUp, 100000, at: wed, cash: 96000),
      )
      .withMove(move(eload, MoveKind.adjustment, -500, at: wed));

  test('a book survives a JSON round trip unchanged', () {
    final b = full();
    final again = Book.fromJson(jsonDecode(jsonEncode(b.toJson())));
    expect(jsonEncode(again.toJson()), jsonEncode(b.toJson()));
    expect(again.shopName, 'Aling Nena Store');
    expect(again.currency, Currency.php);
    expect(again.wallets[1].mode, CommissionMode.rebate);
    expect(again.products.first.denominations, [1000, 1500, 5000]);
    expect(again.sales[1].voided, isTrue);
    expect(again.sales.first.at, wed);
    expect(again.moves.first.discountMinor, 4000);
    expect(again.moves.last.amountMinor, -500);
  });

  test('frozen sale values are kept, not recomputed from today\'s rate', () {
    final b = full();
    final raised = b.withProduct(globe.copyWith(commissionBps: 900));
    final again = Book.fromJson(jsonDecode(jsonEncode(raised.toJson())));
    expect(again.sales.first.commissionMinor, 75);
    expect(again.sales.first.profitMinor, 175);
  });

  test('garbage is a FormatException, unknown codes fall back', () {
    expect(() => Book.fromJson('nope'), throwsFormatException);
    expect(() => Book.fromJson([1, 2]), throwsFormatException);
    expect(() => Book.fromJson({'wallets': 'x'}), throwsFormatException);
    final b = Book.fromJson({
      'currency': 'XYZ',
      'wallets': [
        {'id': 'w', 'name': 'W', 'mode': '??'},
      ],
      'products': [
        {
          'id': 'p',
          'name': 'P',
          'wallet': 'w',
          'category': '??',
          'denoms': [100, -5, 'x', 0],
        },
      ],
    });
    expect(b.currency, Currency.php);
    expect(b.wallets.single.mode, CommissionMode.instant);
    expect(b.products.single.category, ProductCategory.other);
    expect(b.products.single.denominations, [100]);
  });

  test('upsert replaces by id and keeps order', () {
    final b = baseBook().withProduct(globe.copyWith(name: 'Globe/TM'));
    expect(b.products.map((p) => p.name), ['Globe/TM', 'Jio', 'DTH']);
  });

  test('products with sales and wallets in use cannot be removed', () {
    final b = full();
    expect(b.withoutProduct(globe.id), isNull);
    expect(b.withoutProduct(dth.id)!.products.length, 2);
    expect(b.withoutWallet(eload.id), isNull);
    const spare = Wallet(id: 'w9', name: 'Spare');
    expect(b.withWallet(spare).withoutWallet('w9')!.wallets.length, 3);
  });

  test('isSetUp needs a wallet and a product', () {
    expect(Book.empty.isSetUp, isFalse);
    expect(baseBook().isSetUp, isTrue);
  });
}
