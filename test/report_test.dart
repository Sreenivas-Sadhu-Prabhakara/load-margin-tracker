import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/report.dart';

import 'fixtures.dart';

void main() {
  group('periods', () {
    test('day, Monday-start week, month', () {
      expect(dayOf(wed).start, DateTime(2026, 6, 10));
      expect(dayOf(wed).end, DateTime(2026, 6, 11));
      expect(weekOf(wed).start, DateTime(2026, 6, 8)); // Monday
      expect(weekOf(wed).end, DateTime(2026, 6, 15));
      expect(weekOf(DateTime(2026, 6, 14, 23)).start, DateTime(2026, 6, 8));
      expect(weekOf(DateTime(2026, 6, 8)).start, DateTime(2026, 6, 8));
      expect(monthOf(wed).start, DateTime(2026, 6));
      expect(monthOf(DateTime(2026, 12, 31)).end, DateTime(2027));
    });

    test('named periods', () {
      expect(Period.yesterday.range(wed).start, DateTime(2026, 6, 9));
      expect(Period.lastWeek.range(wed).start, DateTime(2026, 6, 1));
      expect(Period.lastWeek.range(wed).end, DateTime(2026, 6, 8));
      expect(Period.last7.range(wed).start, DateTime(2026, 6, 4));
      expect(Period.last7.range(wed).end, DateTime(2026, 6, 11));
      // Week across a year end.
      expect(weekOf(DateTime(2027, 1, 1)).start, DateTime(2026, 12, 28));
    });

    test('ranges are half-open', () {
      final r = dayOf(wed);
      expect(r.contains(DateTime(2026, 6, 10)), isTrue);
      expect(r.contains(DateTime(2026, 6, 10, 23, 59, 59)), isTrue);
      expect(r.contains(DateTime(2026, 6, 11)), isFalse);
    });
  });

  Book week() => baseBook()
      // Wednesday: three Globe ₱15 at ₱16, one ₱50 at ₱51.
      .withSale(sale(globe, eload, 1500, at: wed))
      .withSale(sale(globe, eload, 1500, at: wed))
      .withSale(sale(globe, eload, 1500, at: wed))
      .withSale(sale(globe, eload, 5000, at: wed))
      // A failed one that must not count.
      .withSale(sale(globe, eload, 10000, at: wed, voided: true))
      // Monday: Jio ₹199 at face.
      .withSale(sale(jio, rebateWallet, 19900, at: DateTime(2026, 6, 8, 9)))
      // Last Sunday: outside this week.
      .withSale(sale(globe, eload, 1000, at: DateTime(2026, 6, 7, 20)))
      .withMove(
        move(discountWallet, MoveKind.topUp, 100000, at: wed, cash: 96000),
      );

  test('today totals', () {
    final t = totalsFor(week(), dayOf(wed));
    expect(t.count, 4);
    expect(t.faceMinor, 9500);
    expect(t.collectedMinor, 9900);
    expect(t.commissionMinor, 3 * 75 + 250);
    expect(t.markupMinor, 400);
    expect(t.profitMinor, 875);
    expect(t.marginBps, 884); // 875 / 9900 = 8.838%
    expect(t.profitPerSaleMinor, 218); // 218.75 rounded down
  });

  test('week report: by network, by denomination, discount, voids', () {
    final r = buildReport(week(), Period.thisWeek.range(wed));
    expect(r.totals.count, 5);
    expect(r.totals.profitMinor, 875 + 597);
    expect(r.voidedCount, 1);
    expect(r.topUpDiscountMinor, 4000);

    expect(r.byProduct.map((l) => l.label), ['Globe', 'Jio']);
    expect(r.byProduct.first.totals.profitMinor, 875);

    final denoms = {for (final l in r.byDenomination) l.label: l.totals};
    expect(denoms.keys, ['Jio ₱199', 'Globe ₱15', 'Globe ₱50']);
    expect(denoms['Globe ₱15']!.count, 3);
    expect(denoms['Globe ₱15']!.profitMinor, 525);
    expect(denoms['Globe ₱15']!.profitPerSaleMinor, 175);
    expect(denoms['Globe ₱50']!.profitMinor, 350);
  });

  test('empty period', () {
    final r = buildReport(baseBook(), Period.today.range(wed));
    expect(r.totals.count, 0);
    expect(r.totals.marginBps, isNull);
    expect(r.totals.profitPerSaleMinor, isNull);
    expect(r.byProduct, isEmpty);
  });

  test('daily and weekly series, oldest first', () {
    final days = dailyProfit(week(), wed, 7);
    expect(days.length, 7);
    expect(days.first.$1, DateTime(2026, 6, 4));
    expect(days.last.$1, DateTime(2026, 6, 10));
    expect(days.last.$2, 875);
    expect(days[4].$2, 597); // Monday 8 June
    expect(days[3].$2, 50 + 100); // Sunday 7 June: ₱10 Globe

    final weeks = weeklyProfit(week(), wed, 3);
    expect(
      [for (final w in weeks) w.$1],
      [DateTime(2026, 5, 25), DateTime(2026, 6, 1), DateTime(2026, 6, 8)],
    );
    expect([for (final w in weeks) w.$2], [0, 150, 875 + 597]);
  });

  test('a removed product still reports, under a placeholder name', () {
    final b = week().copyWith(products: [jio, dth]);
    final r = buildReport(b, Period.today.range(wed));
    expect(r.byProduct.single.label, 'Removed product');
  });

  test('the worked example in README and docs adds up', () {
    // Globe / TM at an example 5% with ₱1 markup, instant wallet.
    var b = baseBook();
    for (var i = 0; i < 20; i++) {
      b = b.withSale(sale(globe, eload, 1500, at: wed));
    }
    for (var i = 0; i < 6; i++) {
      b = b.withSale(sale(globe, eload, 5000, at: wed));
    }
    for (var i = 0; i < 2; i++) {
      b = b.withSale(sale(globe, eload, 10000, at: wed));
    }
    final r = buildReport(b, Period.today.range(wed));
    expect(r.totals.count, 28);
    expect(r.totals.faceMinor, 80000);
    expect(r.totals.collectedMinor, 82800);
    expect(r.totals.commissionMinor, 4000);
    expect(r.totals.markupMinor, 2800);
    expect(r.totals.profitMinor, 6800);
    expect(r.totals.marginBps, 821);
    final per = {
      for (final l in r.byDenomination)
        l.label: (l.totals.profitPerSaleMinor, l.totals.profitMinor),
    };
    expect(per['Globe ₱15'], (175, 3500));
    expect(per['Globe ₱50'], (350, 2100));
    expect(per['Globe ₱100'], (600, 1200));
    var debit = 0;
    for (final s in b.sales) {
      debit += s.debitMinor;
    }
    expect(debit, 76000);
  });
}
