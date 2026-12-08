import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole load book as one JSON document on the phone.
///
/// A shop's load book is a few thousand small lines a year; one document is
/// plenty and stays readable. Nothing here opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over storage: the app still adds up, it
  /// just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'loadmargin.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or corrupt document opens as an empty book rather than an
  /// error the shopkeeper cannot act on mid-sale.
  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException {
      return Book.empty;
    }
  }

  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
