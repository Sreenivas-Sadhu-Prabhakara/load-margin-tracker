import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` is all the arithmetic and must run without a device; the
/// whole app must never reach the network.
void main() {
  test('lib/domain imports nothing platform-bound', () {
    const banned = [
      'package:flutter/',
      'dart:ui',
      'dart:io',
      'package:shared_preferences/',
    ];
    final offences = <String>[];
    for (final f in Directory('lib/domain').listSync().whereType<File>()) {
      for (final line in f.readAsLinesSync()) {
        final l = line.trim();
        if (!l.startsWith('import ') && !l.startsWith('export ')) continue;
        for (final b in banned) {
          if (l.contains(b)) offences.add('${f.path}: $l');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing in lib makes a network call', () {
    const banned = [
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
    ];
    final offences = <String>[];
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final src = e.readAsStringSync();
      for (final b in banned) {
        if (src.contains(b)) offences.add('${e.path}: $b');
      }
    }
    expect(offences, isEmpty);
  });
}
