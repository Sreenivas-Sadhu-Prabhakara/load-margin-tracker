import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // No storage still means a working calculator; the home screen says the
  // book is not being kept.
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }
  runApp(LoadMarginApp(store: BookStore(repository)));
}

class LoadMarginApp extends StatefulWidget {
  const LoadMarginApp({required this.store, super.key});

  final BookStore store;

  @override
  State<LoadMarginApp> createState() => _LoadMarginAppState();
}

class _LoadMarginAppState extends State<LoadMarginApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BookScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Load Margin',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
