import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rules table is context only, but it must not send a reader to a
/// replaced rule or name a KYC rule where none was found.
void main() {
  for (final path in ['README.md', 'docs/index.html']) {
    test('$path cites current e-money and KYC rules', () {
      final s = File(path).readAsStringSync();
      expect(s, contains('1166'));
      expect(s, isNot(contains('Direction, 2016')));
      expect(s, contains('non-bank wallet'));
    });
  }
}
