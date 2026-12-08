import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/money.dart';

void main() {
  group('parseMoney', () {
    test('reads the shapes a shopkeeper types', () {
      expect(parseMoney('15'), 1500);
      expect(parseMoney('1,200'), 120000);
      expect(parseMoney('₱99.50'), 9950);
      expect(parseMoney('Rs 199'), 19900);
      expect(parseMoney('299/-'), 29900);
      expect(parseMoney('0.5'), 50);
      expect(parseMoney(' 20 '), 2000);
    });

    test('rejects what is not an amount, never rounds', () {
      expect(parseMoney(''), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney('1.234'), isNull);
      expect(parseMoney('-5'), isNull);
      expect(parseMoney('9999999999'), isNull);
    });

    test('negative only when asked for', () {
      expect(parseMoney('-30', allowNegative: true), -3000);
    });

    test('caps at maxAmountMinor', () {
      expect(parseMoney('10000000'), maxAmountMinor);
      expect(parseMoney('10000000.01'), isNull);
    });
  });

  group('formatMoney', () {
    test('groups by currency and hides zero centavos', () {
      expect(formatMoney(120000, Currency.php), '₱1,200');
      expect(formatMoney(12345600, Currency.inr), '₹1,23,456');
      expect(formatMoney(9950, Currency.php), '₱99.50');
      expect(formatMoney(-3000, Currency.php), '-₱30');
      expect(formatMoney(5, Currency.inr), '₹0.05');
    });

    test('input and decimal strings round-trip', () {
      for (final v in [0, 5, 1500, 9950, 120000]) {
        expect(parseMoney(minorToInputString(v)), v);
      }
      expect(minorToDecimalString(-3050), '-30.50');
      expect(minorToDecimalString(1500), '15.00');
    });
  });

  group('rates in basis points', () {
    test('parsePercentToBps', () {
      expect(parsePercentToBps('3.5'), 350);
      expect(parsePercentToBps('3.75%'), 375);
      expect(parsePercentToBps('10'), 1000);
      expect(parsePercentToBps('0'), 0);
      expect(parsePercentToBps('100'), 10000);
      expect(parsePercentToBps('100.01'), isNull);
      expect(parsePercentToBps('3.755'), isNull);
      expect(parsePercentToBps('-1'), isNull);
      expect(parsePercentToBps('x'), isNull);
    });

    test('formatBps drops trailing zeros', () {
      expect(formatBps(350), '3.5%');
      expect(formatBps(375), '3.75%');
      expect(formatBps(400), '4%');
      expect(formatBps(5), '0.05%');
      expect(formatBps(-120), '-1.2%');
    });

    test('applyRate rounds half up to the centavo', () {
      expect(applyRate(1000, 350), 35); // ₱10 at 3.5% = 35c
      expect(applyRate(1500, 350), 53); // 52.5c → 53c
      expect(applyRate(1500, 340), 51); // 51.0c
      expect(applyRate(1500, 333), 50); // 49.95c → 50c
      expect(applyRate(1500, 330), 50); // 49.5c → 50c
      expect(applyRate(1500, 329), 49); // 49.35c → 49c
      expect(applyRate(0, 500), 0);
      expect(applyRate(maxAmountMinor, fullRateBps), maxAmountMinor);
    });

    test('ratioBps', () {
      expect(ratioBps(175, 1600), 1094); // 10.9375% → 10.94%
      expect(ratioBps(0, 1600), 0);
      expect(ratioBps(1, 0), isNull);
      expect(ratioBps(-100, 1000), -1000);
    });
  });
}
