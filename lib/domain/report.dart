/// Profit from load alone, by day, by week, by product and by denomination.
library;

import 'book.dart';
import 'money.dart';

/// A half-open span of local time, [start, end).
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

DateTime dayStart(DateTime t) => DateTime(t.year, t.month, t.day);

/// Calendar arithmetic, not 24-hour steps, so a DST change cannot shift a day.
DateTime addDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

DateRange dayOf(DateTime t) {
  final d = dayStart(t);
  return DateRange(d, addDays(d, 1));
}

/// Monday-to-Sunday week containing [t].
DateRange weekOf(DateTime t) {
  final d = dayStart(t);
  final monday = addDays(d, -(d.weekday - DateTime.monday));
  return DateRange(monday, addDays(monday, 7));
}

DateRange monthOf(DateTime t) =>
    DateRange(DateTime(t.year, t.month), DateTime(t.year, t.month + 1));

/// The [n] calendar days ending with today.
DateRange lastNDays(DateTime now, int n) {
  final end = addDays(dayStart(now), 1);
  return DateRange(addDays(end, -n), end);
}

enum Period {
  today('Today'),
  yesterday('Yesterday'),
  thisWeek('This week'),
  lastWeek('Last week'),
  last7('Last 7 days'),
  thisMonth('This month');

  const Period(this.label);

  final String label;

  DateRange range(DateTime now) => switch (this) {
    Period.today => dayOf(now),
    Period.yesterday => dayOf(addDays(dayStart(now), -1)),
    Period.thisWeek => weekOf(now),
    Period.lastWeek => weekOf(addDays(weekOf(now).start, -1)),
    Period.last7 => lastNDays(now, 7),
    Period.thisMonth => monthOf(now),
  };
}

/// Totals over a set of live sales.
class Totals {
  const Totals({
    this.count = 0,
    this.faceMinor = 0,
    this.collectedMinor = 0,
    this.commissionMinor = 0,
    this.markupMinor = 0,
  });

  final int count;
  final int faceMinor;
  final int collectedMinor;
  final int commissionMinor;
  final int markupMinor;

  int get profitMinor => commissionMinor + markupMinor;

  /// Profit as a share of cash collected.
  int? get marginBps => ratioBps(profitMinor, collectedMinor);

  /// Average profit per load sold, rounded down; null with no sales.
  int? get profitPerSaleMinor => count == 0 ? null : profitMinor ~/ count;

  Totals add(Sale s) => Totals(
    count: count + 1,
    faceMinor: faceMinor + s.faceMinor,
    collectedMinor: collectedMinor + s.priceMinor,
    commissionMinor: commissionMinor + s.commissionMinor,
    markupMinor: markupMinor + s.markupMinor,
  );
}

class Line {
  const Line(this.label, this.totals);

  final String label;
  final Totals totals;
}

class Report {
  const Report({
    required this.range,
    required this.totals,
    required this.byProduct,
    required this.byDenomination,
    required this.topUpDiscountMinor,
    required this.voidedCount,
  });

  final DateRange range;
  final Totals totals;

  /// Highest profit first.
  final List<Line> byProduct;

  /// One line per product + face value, highest profit first. This is the
  /// table that shows which denominations actually pay.
  final List<Line> byDenomination;

  /// Float received over cash paid on top-ups in the range.
  final int topUpDiscountMinor;

  final int voidedCount;
}

Iterable<Sale> liveSalesIn(Book book, DateRange range) =>
    book.sales.where((s) => !s.voided && range.contains(s.at));

Totals totalsFor(Book book, DateRange range) {
  var t = const Totals();
  for (final s in liveSalesIn(book, range)) {
    t = t.add(s);
  }
  return t;
}

Report buildReport(Book book, DateRange range) {
  var total = const Totals();
  final byProduct = <String, Totals>{};
  final byDenom = <String, Totals>{};
  final denomLabel = <String, String>{};
  for (final s in liveSalesIn(book, range)) {
    total = total.add(s);
    byProduct[s.productId] = (byProduct[s.productId] ?? const Totals()).add(s);
    final key = '${s.productId}|${s.faceMinor}';
    byDenom[key] = (byDenom[key] ?? const Totals()).add(s);
    denomLabel[key] =
        '${_productName(book, s.productId)} '
        '${formatMoney(s.faceMinor, book.currency)}';
  }
  var discount = 0;
  for (final m in book.moves) {
    if (range.contains(m.at)) discount += m.discountMinor;
  }
  List<Line> sorted(Map<String, Totals> m, String Function(String) label) {
    final lines = [for (final e in m.entries) Line(label(e.key), e.value)];
    lines.sort((a, b) {
      final c = b.totals.profitMinor.compareTo(a.totals.profitMinor);
      return c != 0 ? c : a.label.compareTo(b.label);
    });
    return lines;
  }

  return Report(
    range: range,
    totals: total,
    byProduct: sorted(byProduct, (id) => _productName(book, id)),
    byDenomination: sorted(byDenom, (k) => denomLabel[k]!),
    topUpDiscountMinor: discount,
    voidedCount: book.sales
        .where((s) => s.voided && range.contains(s.at))
        .length,
  );
}

/// Profit per day for the [n] days ending today, oldest first.
List<(DateTime, int)> dailyProfit(Book book, DateTime now, int n) {
  final first = lastNDays(now, n).start;
  return [
    for (var i = 0; i < n; i++)
      (
        addDays(first, i),
        totalsFor(book, dayOf(addDays(first, i))).profitMinor,
      ),
  ];
}

/// Profit per Monday-start week for the [n] weeks ending this week, oldest
/// first.
List<(DateTime, int)> weeklyProfit(Book book, DateTime now, int n) {
  final thisMonday = weekOf(now).start;
  return [
    for (var i = n - 1; i >= 0; i--)
      (
        addDays(thisMonday, -7 * i),
        totalsFor(book, weekOf(addDays(thisMonday, -7 * i))).profitMinor,
      ),
  ];
}

String _productName(Book book, String id) =>
    book.productById(id)?.name ?? 'Removed product';
