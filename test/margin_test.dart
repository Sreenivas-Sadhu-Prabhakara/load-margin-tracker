import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/margin.dart';

import 'fixtures.dart';

void main() {
  test('instant wallet: charged face less commission', () {
    final q = quoteSale(product: globe, wallet: eload, faceMinor: 1500);
    expect(q.priceMinor, 1600); // ₱15 + ₱1 markup
    expect(q.commissionMinor, 75); // 5% of ₱15
    expect(q.debitMinor, 1425);
    expect(q.costMinor, 1425);
    expect(q.markupMinor, 100);
    expect(q.profitMinor, 175);
    expect(q.marginBps, 1094);
  });

  test('rebate and top-up-discount wallets are charged full face', () {
    final r = quoteSale(product: jio, wallet: rebateWallet, faceMinor: 19900);
    expect(r.debitMinor, 19900);
    expect(r.commissionMinor, 597);
    expect(r.profitMinor, 597);
    final d = quoteSale(product: dth, wallet: discountWallet, faceMinor: 30000);
    expect(d.debitMinor, 30000);
    expect(d.profitMinor, 1200);
  });

  test('the economics do not depend on how commission is paid', () {
    for (final w in [eload, rebateWallet, discountWallet]) {
      final q = quoteSale(product: globe, wallet: w, faceMinor: 5000);
      expect(q.profitMinor, 350, reason: w.mode.name);
    }
  });

  test('a price the shopkeeper overrides is respected, even below face', () {
    final q = quoteSale(
      product: globe,
      wallet: eload,
      faceMinor: 1000,
      priceMinor: 950,
    );
    expect(q.markupMinor, -50);
    expect(q.profitMinor, 0); // 50c commission, 50c discount
  });

  test('zero rate, zero markup earns nothing', () {
    final q = quoteSale(
      product: globe.copyWith(commissionBps: 0, markupMinor: 0),
      wallet: eload,
      faceMinor: 1000,
    );
    expect(q.profitMinor, 0);
    expect(q.debitMinor, 1000);
  });

  test('checkSale names the first problem', () {
    String? c({int? face = 1000, int? price = 1000, bool product = true}) =>
        checkSale(
          product: product ? globe : null,
          wallet: eload,
          faceMinor: face,
          priceMinor: price,
        );
    expect(c(), isNull);
    expect(c(product: false), contains('Pick'));
    expect(c(face: null), contains('load amount'));
    expect(c(face: 0), contains('more than zero'));
    expect(c(price: null), contains('customer paid'));
    expect(c(price: -1), contains('not valid'));
    expect(
      checkSale(product: globe, wallet: null, faceMinor: 1, priceMinor: 1),
      contains('wallet'),
    );
  });
}
