import 'package:flutter/material.dart';

import '../domain/money.dart';
import 'app_scope.dart';
import 'float_screen.dart';
import 'report_screen.dart';
import 'setup_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    if (!store.book.isSetUp) return const WelcomeScreen();
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: const [
            TodayScreen(),
            ReportScreen(),
            FloatScreen(),
            SetupScreen(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Report'),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Float',
          ),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Setup'),
        ],
      ),
    );
  }
}

/// First run: pick the market, get a starter list to edit.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final store = BookScope.read(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                Text('Load Margin', style: t.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  'Does selling load pay? Log each load you sell and see the '
                  'commission, your wallet float and the profit from load '
                  'alone — today and this week.',
                  style: t.bodyLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Everything stays on this phone. No account.',
                  style: t.bodyMedium,
                ),
                const SizedBox(height: 28),
                Text('Where is your shop?', style: t.titleMedium),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => store.startWith(Currency.php),
                  child: const Text('Philippines — pesos (₱)'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => store.startWith(Currency.inr),
                  child: const Text('India — rupees (₹)'),
                ),
                const SizedBox(height: 16),
                Text(
                  'You get a starter list of networks and one wallet. Every '
                  'commission rate starts at 0% — enter the rate from your '
                  'own retailer terms in Setup.',
                  style: t.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
