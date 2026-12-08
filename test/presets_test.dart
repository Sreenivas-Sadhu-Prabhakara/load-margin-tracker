import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/money.dart';
import 'package:load_margin/domain/presets.dart';

import 'fixtures.dart';

void main() {
  test('starter books are set up and assume no commission rate', () {
    for (final c in Currency.values) {
      final b = starterBook(c);
      expect(b.isSetUp, isTrue);
      expect(b.currency, c);
      for (final p in b.products) {
        expect(p.commissionBps, 0, reason: p.name);
        expect(b.walletById(p.walletId), isNotNull, reason: p.name);
      }
      expect(productsWithoutRate(b).length, b.products.length);
    }
  });

  test('suggested faces: preset list, then most sold, sorted', () {
    var b = baseBook();
    expect(suggestedFaces(b, globe.id), [1000, 1500, 5000]);
    for (var i = 0; i < 3; i++) {
      b = b.withSale(sale(globe, eload, 3000, at: wed));
    }
    b = b.withSale(sale(globe, eload, 2000, at: wed));
    b = b.withSale(sale(globe, eload, 9900, at: wed, voided: true));
    expect(suggestedFaces(b, globe.id), [1000, 1500, 2000, 3000, 5000]);
    expect(suggestedFaces(b, globe.id, limit: 4), [1000, 1500, 3000, 5000]);
    expect(suggestedFaces(b, 'nope'), isEmpty);
  });
}
