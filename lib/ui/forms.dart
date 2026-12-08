import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'widgets.dart';

Future<void> editProduct(BuildContext context, Product? product) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ProductForm(product: product),
      ),
    );

Future<void> editWallet(BuildContext context, Wallet? wallet) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WalletForm(wallet: wallet),
      ),
    );

/// Turns `10, 15, 50` into minor units; null if any part is not an amount.
List<int>? parseDenominations(String raw) {
  final out = <int>[];
  for (final part in raw.split(RegExp(r'[,\s]+'))) {
    if (part.isEmpty) continue;
    final v = parseMoney(part);
    if (v == null || v <= 0) return null;
    if (!out.contains(v)) out.add(v);
  }
  return out..sort();
}

class ProductForm extends StatefulWidget {
  const ProductForm({this.product, super.key});

  final Product? product;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final TextEditingController _name;
  late final TextEditingController _rate;
  late final TextEditingController _markup;
  late final TextEditingController _denoms;
  late ProductCategory _category;
  String? _walletId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _rate = TextEditingController(
      text: p == null || p.commissionBps == 0
          ? ''
          : formatBps(p.commissionBps).replaceAll('%', ''),
    );
    _markup = TextEditingController(
      text: p == null ? '0' : minorToInputString(p.markupMinor),
    );
    _denoms = TextEditingController(
      text: p == null ? '' : p.denominations.map(minorToInputString).join(', '),
    );
    _category = p?.category ?? ProductCategory.mobileLoad;
    _walletId = p?.walletId;
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _markup.dispose();
    _denoms.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    _walletId ??= book.wallets.isEmpty ? null : book.wallets.first.id;
    final p = widget.product;
    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? 'Add network or service' : 'Edit ${p.name}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('product-name'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name (e.g. Globe, Jio, GCash cash-in)',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ProductCategory>(
            isExpanded: true,
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Kind'),
            items: [
              for (final c in ProductCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (c) => setState(() => _category = c ?? _category),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _walletId,
            decoration: const InputDecoration(labelText: 'Loaded from wallet'),
            items: [
              for (final w in book.wallets)
                DropdownMenuItem(value: w.id, child: Text(w.name)),
            ],
            onChanged: (id) => setState(() => _walletId = id),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('product-rate'),
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Commission % on face value',
              suffixText: '%',
              helperText: 'From your retailer terms — check current rates.',
            ),
          ),
          const SizedBox(height: 12),
          MoneyField(
            key: const Key('product-markup'),
            controller: _markup,
            label: 'Markup added to each sale',
            currency: book.currency,
            helper: 'Check your telco/platform terms allow it.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('product-denoms'),
            controller: _denoms,
            decoration: const InputDecoration(
              labelText: 'Quick amounts (e.g. 10, 20, 50)',
              helperText: 'Amounts you sell often also appear by themselves.',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Save')),
          if (p != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _delete, child: const Text('Remove')),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final rate = parsePercentToBps(_rate.text.isEmpty ? '0' : _rate.text);
    final markup = parseMoney(_markup.text.isEmpty ? '0' : _markup.text);
    final denoms = parseDenominations(_denoms.text);
    final String? error;
    if (_name.text.trim().isEmpty) {
      error = 'Give it a name.';
    } else if (_walletId == null) {
      error = 'Add a wallet first.';
    } else if (rate == null) {
      error =
          'Commission must be a percentage from 0 to 100, '
          'up to two decimals.';
    } else if (markup == null) {
      error = 'Markup must be an amount, e.g. 2 or 1.50.';
    } else if (denoms == null) {
      error = 'Quick amounts must be numbers separated by commas.';
    } else {
      error = null;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final navigator = Navigator.of(context);
    await store.saveProduct(
      id: widget.product?.id,
      name: _name.text,
      walletId: _walletId!,
      category: _category,
      commissionBps: rate!,
      markupMinor: markup!,
      denominations: denoms!,
    );
    navigator.pop();
  }

  Future<void> _delete() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    if (await store.deleteProduct(widget.product!.id)) {
      navigator.pop();
    } else {
      setState(
        () => _error =
            'This has sales on record, so it stays — the reports need it.',
      );
    }
  }
}

class WalletForm extends StatefulWidget {
  const WalletForm({this.wallet, super.key});

  final Wallet? wallet;

  @override
  State<WalletForm> createState() => _WalletFormState();
}

class _WalletFormState extends State<WalletForm> {
  late final TextEditingController _name;
  late final TextEditingController _alert;
  late CommissionMode _mode;
  String? _error;

  @override
  void initState() {
    super.initState();
    final w = widget.wallet;
    _name = TextEditingController(text: w?.name ?? '');
    _alert = TextEditingController(
      text: w == null || w.lowAlertMinor == 0
          ? ''
          : minorToInputString(w.lowAlertMinor),
    );
    _mode = w?.mode ?? CommissionMode.instant;
  }

  @override
  void dispose() {
    _name.dispose();
    _alert.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final w = widget.wallet;
    return Scaffold(
      appBar: AppBar(title: Text(w == null ? 'Add wallet' : 'Edit ${w.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('wallet-name'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name (retailer SIM, e-load app, recharge portal)',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'How does it pay you commission?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          RadioGroup<CommissionMode>(
            groupValue: _mode,
            onChanged: (m) => setState(() => _mode = m ?? _mode),
            child: Column(
              children: [
                for (final m in CommissionMode.values)
                  RadioListTile<CommissionMode>(
                    value: m,
                    title: Text(m.label),
                    subtitle: Text(switch (m) {
                      CommissionMode.instant =>
                        'Wallet is charged face value minus commission.',
                      CommissionMode.rebate =>
                        'Charged full face value; commission arrives later.',
                      CommissionMode.topUpDiscount =>
                        'Charged full face value; you paid less than face '
                            'when you topped up.',
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MoneyField(
            key: const Key('wallet-alert'),
            controller: _alert,
            label: 'Warn me when float falls below',
            currency: book.currency,
            helper: 'Leave blank for no warning.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Save')),
          if (w != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _delete, child: const Text('Remove')),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final alert = _alert.text.trim().isEmpty ? 0 : parseMoney(_alert.text);
    if (_name.text.trim().isEmpty || alert == null) {
      setState(() => _error = 'Give it a name and a valid alert amount.');
      return;
    }
    final navigator = Navigator.of(context);
    await store.saveWallet(
      id: widget.wallet?.id,
      name: _name.text,
      mode: _mode,
      lowAlertMinor: alert,
    );
    navigator.pop();
  }

  Future<void> _delete() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    if (await store.deleteWallet(widget.wallet!.id)) {
      navigator.pop();
    } else {
      setState(
        () => _error =
            'Still used by a product, a sale or a top-up, so it stays.',
      );
    }
  }
}
