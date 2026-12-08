import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/float.dart';
import 'package:load_margin/domain/report.dart';

import 'fixtures.dart';

void main() {
  test('balance = credits − live sale debits', () {
    final b = baseBook()
        .withMove(move(eload, MoveKind.adjustment, 100000, at: wed))
        .withMove(move(eload, MoveKind.topUp, 50000, at: wed, cash: 50000))
        .withSale(sale(globe, eload, 1500, at: wed)) // −1425
        .withSale(sale(globe, eload, 5000, at: wed)) // −4750
        .withSale(sale(globe, eload, 1000, at: wed, voided: true));
    expect(walletBalance(b, eload.id), 150000 - 1425 - 4750);
    expect(walletBalance(b, rebateWallet.id), 0);
  });

  test('a negative correction lowers the balance', () {
    final b = baseBook()
        .withMove(move(eload, MoveKind.adjustment, 10000, at: wed))
        .withMove(move(eload, MoveKind.adjustment, -2500, at: wed));
    expect(walletBalance(b, eload.id), 7500);
  });

  test('rebate wallet: pending commission until the rebate arrives', () {
    var b = baseBook()
        .withMove(move(rebateWallet, MoveKind.topUp, 100000, at: wed))
        .withSale(sale(jio, rebateWallet, 19900, at: wed)) // 597
        .withSale(sale(jio, rebateWallet, 29900, at: wed)) // 897
        .withSale(sale(jio, rebateWallet, 10000, at: wed, voided: true));
    expect(pendingRebate(b, rebateWallet.id), 1494);
    b = b.withMove(move(rebateWallet, MoveKind.rebate, 1000, at: wed));
    expect(pendingRebate(b, rebateWallet.id), 494);
    expect(walletBalance(b, rebateWallet.id), 100000 - 19900 - 29900 + 1000);
    // Instant wallets never owe a rebate.
    expect(pendingRebate(b, eload.id), 0);
  });

  test('days left at the last-7-day pace, low-float alert', () {
    var b = baseBook().withMove(
      move(eload, MoveKind.adjustment, 40000, at: addDays(wed, -10)),
    );
    // ₱50 Globe every day for the last 7 days: debit 4750/day.
    for (var i = 0; i < 7; i++) {
      b = b.withSale(sale(globe, eload, 5000, at: addDays(wed, -i)));
    }
    // A sale 8 days ago is outside the window but still in the balance.
    b = b.withSale(sale(globe, eload, 5000, at: addDays(wed, -8)));
    final f = floatStatus(b, eload, wed);
    expect(f.balanceMinor, 40000 - 8 * 4750);
    expect(f.avgDailyDebitMinor, 4750);
    expect(f.daysLeft, 0); // 2000 left, 4750/day
    expect(f.isLow, isTrue); // alert at ₱500
  });

  test('no recent sales: days left unknown; overdrawn: zero days', () {
    final quiet = baseBook().withMove(
      move(eload, MoveKind.adjustment, 90000, at: wed),
    );
    final f = floatStatus(quiet, eload, wed);
    expect(f.daysLeft, isNull);
    expect(f.isLow, isFalse);

    final over = baseBook().withSale(sale(globe, eload, 5000, at: wed));
    expect(floatStatus(over, eload, wed).daysLeft, 0);
  });

  test('no alert set means never low', () {
    final b = baseBook().withSale(sale(jio, rebateWallet, 10000, at: wed));
    expect(floatStatus(b, rebateWallet, wed).isLow, isFalse);
  });

  test('reconcile: the correction that matches the wallet app', () {
    final b = baseBook()
        .withMove(move(eload, MoveKind.topUp, 100000, at: wed))
        .withSale(sale(globe, eload, 1500, at: wed));
    expect(reconcileAdjustment(b, eload.id, 98575), 0);
    expect(reconcileAdjustment(b, eload.id, 98000), -575);
    expect(reconcileAdjustment(b, eload.id, 99000), 425);
    final fixed = b.withMove(move(eload, MoveKind.adjustment, -575, at: wed));
    expect(walletBalance(fixed, eload.id), 98000);
  });
}
