import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/export.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'forms.dart';
import 'widgets.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final cur = book.currency;
    return Scaffold(
      appBar: AppBar(title: const Text('Setup')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          TextFormField(
            key: ValueKey('shop-${book.shopName}'),
            initialValue: book.shopName,
            decoration: const InputDecoration(labelText: 'Shop name'),
            onFieldSubmitted: store.setShopName,
          ),
          const SizedBox(height: 12),
          SegmentedButton<Currency>(
            segments: const [
              ButtonSegment(value: Currency.php, label: Text('₱ Pesos')),
              ButtonSegment(value: Currency.inr, label: Text('₹ Rupees')),
            ],
            selected: {cur},
            onSelectionChanged: (s) => store.setCurrency(s.first),
          ),
          const SectionTitle('Networks and services'),
          const Text(
            'Commission % comes from your own retailer or distributor terms '
            '— check them; they change. Markup is what you add on top of '
            'face value (0 if you sell at face).',
          ),
          for (final p in book.products)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(p.name),
              subtitle: Text(
                '${formatBps(p.commissionBps)} commission'
                '${p.markupMinor == 0 ? '' : ' · +${formatMoney(p.markupMinor, cur)} markup'}'
                ' · ${book.walletById(p.walletId)?.name ?? 'no wallet'}',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => editProduct(context, p),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => editProduct(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Add network or service'),
            ),
          ),
          const SectionTitle('Wallets'),
          for (final w in book.wallets)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(w.name),
              subtitle: Text(
                '${w.mode.label}'
                '${w.lowAlertMinor == 0 ? '' : ' · alert below ${formatMoney(w.lowAlertMinor, cur)}'}',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => editWallet(context, w),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => editWallet(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Add wallet'),
            ),
          ),
          const SectionTitle('Export'),
          const Text(
            'Copies a CSV to the clipboard. Paste it into a note or a '
            'message to yourself — it is your only backup.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _copy(context, salesCsv(book), 'Sales'),
                child: const Text('Copy sales CSV'),
              ),
              OutlinedButton(
                onPressed: () => _copy(context, movesCsv(book), 'Wallet'),
                child: const Text('Copy wallet CSV'),
              ),
            ],
          ),
          const SectionTitle('Danger'),
          OutlinedButton(
            onPressed: () => _deleteAll(context),
            child: const Text('Delete everything on this phone'),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String csv, String what) async {
    await Clipboard.setData(ClipboardData(text: csv));
    if (context.mounted) toast(context, '$what CSV copied.');
  }

  Future<void> _deleteAll(BuildContext context) async {
    final store = BookScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'Every sale, wallet and setting on this phone. There is no other '
          'copy. Export first if you need the numbers.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) await store.deleteEverything();
  }
}
