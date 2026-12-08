/// Money and rates for the load book.
///
/// Every amount is a whole number of **minor units** in an `int` — paise for
/// rupees, centavos for pesos — so a month of ₱15 loads adds up exactly.
/// Rates are **basis points** (1% = 100 bp), also integers, so a 3.75%
/// commission is the exact number 375, never 0.0375 in binary.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits left of the decimal point.
enum DigitGrouping {
  /// `12,34,567`
  indian,

  /// `1,234,567`
  western,
}

/// The two currencies the book supports. Both have 100 minor units per unit.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  static const int minorUnitsPerMajor = 100;

  /// Parses a stored code, falling back to [Currency.php].
  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.php;
  }
}

/// The largest amount one line may hold: 1,00,00,000 (ten million) major
/// units. A load or a top-up bigger than that is a slipped finger.
const int maxAmountMinor = 1000000000;

/// 100% in basis points.
const int fullRateBps = 10000;

String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// `₱1,200`, `₹2.50`, `-₱30`. Centavos/paise shown only when non-zero.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = StringBuffer(groupDigits('$major', currency.grouping));
  if (frac != 0) body.write('.${frac.toString().padLeft(2, '0')}');
  return '${negative ? '-' : ''}${withSymbol ? currency.symbol : ''}$body';
}

/// `200` or `200.50` — what goes back into an editable field.
String minorToInputString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = frac == 0
      ? '$major'
      : '$major.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}$body';
}

/// `200.00` — for CSV, so a spreadsheet reads it as a number.
String minorToDecimalString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = (abs % Currency.minorUnitsPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$major.$frac';
}

final RegExp _decimal = RegExp(r'^(-)?(\d+)(?:\.(\d{1,2}))?$');

/// Reads `200`, `1,200`, `₱200.50`, `Rs 99`, `200/-` into minor units.
///
/// Returns null for anything else, for more than two decimals (rejected, not
/// rounded) and for amounts beyond [maxAmountMinor]. A leading minus is only
/// accepted when [allowNegative] is set (wallet corrections).
int? parseMoney(String raw, {bool allowNegative = false}) {
  var s = raw.trim().toLowerCase().replaceAll(' ', '');
  for (final marker in const ['₹', '₱', 'rs.', 'rs', 'php', 'inr', 'p']) {
    if (s.startsWith(marker)) {
      s = s.substring(marker.length);
      break;
    }
  }
  if (s.endsWith('/-')) s = s.substring(0, s.length - 2);
  s = s.replaceAll(',', '');
  final m = _decimal.firstMatch(s);
  if (m == null) return null;
  if (m.group(1) != null && !allowNegative) return null;
  final majorText = m.group(2)!;
  if (majorText.length > 9) return null;
  final major = int.parse(majorText);
  final frac = int.parse((m.group(3) ?? '').padRight(2, '0'));
  final minor = major * Currency.minorUnitsPerMajor + frac;
  if (minor > maxAmountMinor) return null;
  return m.group(1) != null ? -minor : minor;
}

/// `3.75%` for 375 bp; `4%` for 400 bp.
String formatBps(int bps) {
  final negative = bps < 0;
  final abs = negative ? -bps : bps;
  final whole = abs ~/ 100;
  final frac = abs % 100;
  var body = '$whole';
  if (frac != 0) {
    body += '.${frac.toString().padLeft(2, '0')}';
    if (body.endsWith('0')) body = body.substring(0, body.length - 1);
  }
  return '${negative ? '-' : ''}$body%';
}

/// `3.75` → 375 bp. At most two decimals, between 0% and 100%.
int? parsePercentToBps(String raw) {
  var s = raw.trim();
  if (s.endsWith('%')) s = s.substring(0, s.length - 1).trim();
  final m = RegExp(r'^(\d{1,3})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final bps =
      int.parse(m.group(1)!) * 100 +
      int.parse((m.group(2) ?? '').padRight(2, '0'));
  return bps > fullRateBps ? null : bps;
}

/// [amountMinor] × [bps] / 10000, rounded half up to the nearest minor unit.
///
/// Half-up on a non-negative amount: ₱15 at 3.5% is 52.5 centavos → 53.
/// Distributors differ in how they round; one centavo per sale either way.
int applyRate(int amountMinor, int bps) {
  final product = amountMinor * bps;
  final q = product ~/ fullRateBps;
  final r = product % fullRateBps;
  return r * 2 >= fullRateBps ? q + 1 : q;
}

/// [part] as basis points of [whole], rounded half up; null when [whole] is 0.
int? ratioBps(int part, int whole) {
  if (whole == 0) return null;
  final negative = (part < 0) != (whole < 0);
  final p = part.abs() * fullRateBps;
  final w = whole.abs();
  var q = p ~/ w;
  if ((p % w) * 2 >= w) q += 1;
  return negative ? -q : q;
}
