import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/float.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Wallet float: what each loading wallet should hold, how long it lasts,
/// and the top-ups, rebates and corrections behind it.
class FloatScreen extends StatelessWidget {
  const FloatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final cur = book.currency;
    final moves = [...book.moves]..sort((a, b) => b.at.compareTo(a.at));
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet float')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          for (final f in allFloat(book, store.now())) ...[
            _WalletCard(status: f, currency: cur),
            const SizedBox(height: 12),
          ],
          const SectionTitle('Top-ups and corrections'),
          if (moves.isEmpty)
            const Text(
              'None yet. Record your wallet\'s current balance with '
              '"Match to app" to start.',
            ),
          for (final mv in moves.take(60))
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                '${mv.kind.label} · ${book.walletById(mv.walletId)?.name ?? ''}',
              ),
              subtitle: Text(
                '${shortDate(mv.at)} ${clock(mv.at)}'
                '${mv.kind == MoveKind.topUp ? ' · paid ${formatMoney(mv.cashMinor, cur)}' : ''}'
                '${mv.note.isEmpty ? '' : ' · ${mv.note}'}',
              ),
              trailing: Text(
                '${mv.amountMinor > 0 ? '+' : ''}${formatMoney(mv.amountMinor, cur)}',
              ),
              onLongPress: () => _confirmDelete(context, mv),
            ),
          if (moves.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Long-press an entry to delete a mistake.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WalletMove mv) async {
    final store = BookScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text(
          'The wallet balance will be worked out without it.',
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
    if (yes == true) await store.deleteMove(mv.id);
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.status, required this.currency});

  final FloatStatus status;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final w = status.wallet;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    String m(int v) => formatMoney(v, currency);
    final days = status.daysLeft;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(w.name, style: t.titleMedium),
            Text(w.mode.label, style: t.bodySmall),
            const SizedBox(height: 8),
            Text(
              m(status.balanceMinor),
              style: t.headlineMedium?.copyWith(
                color: status.isLow || status.balanceMinor < 0
                    ? scheme.error
                    : null,
              ),
            ),
            if (status.isLow)
              Text(
                'Below your alert of ${m(w.lowAlertMinor)}',
                style: TextStyle(color: scheme.error),
              ),
            const SizedBox(height: 4),
            Text(
              days == null
                  ? 'No sales through this wallet in the last 7 days.'
                  : status.balanceMinor <= 0
                  ? 'Empty — top up before the next sale.'
                  : 'Uses about ${m(status.avgDailyDebitMinor)} a day · '
                        'lasts about $days day${days == 1 ? '' : 's'}',
            ),
            if (w.mode == CommissionMode.rebate)
              Text(
                'Commission not yet credited: ${m(status.pendingRebateMinor)}',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => _moveDialog(context, w, MoveKind.topUp),
                  child: const Text('Top up'),
                ),
                if (w.mode == CommissionMode.rebate)
                  OutlinedButton(
                    onPressed: () => _moveDialog(context, w, MoveKind.rebate),
                    child: const Text('Rebate received'),
                  ),
                OutlinedButton(
                  onPressed: () => _matchDialog(context, w),
                  child: const Text('Match to app'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _moveDialog(
    BuildContext context,
    Wallet w,
    MoveKind kind,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MoveDialog(wallet: w, kind: kind, currency: currency),
    );
    if (saved == true && context.mounted) toast(context, 'Saved.');
  }

  Future<void> _matchDialog(BuildContext context, Wallet w) async {
    final diff = await showDialog<int>(
      context: context,
      builder: (_) => _MatchDialog(wallet: w, currency: currency),
    );
    if (diff == null || !context.mounted) return;
    toast(
      context,
      diff == 0
          ? 'Already matches.'
          : 'Correction of ${formatMoney(diff, currency)} recorded.',
    );
  }
}

/// Top-up or rebate. Owns its controllers so they outlive the closing
/// animation.
class _MoveDialog extends StatefulWidget {
  const _MoveDialog({
    required this.wallet,
    required this.kind,
    required this.currency,
  });

  final Wallet wallet;
  final MoveKind kind;
  final Currency currency;

  @override
  State<_MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<_MoveDialog> {
  final _amount = TextEditingController();
  final _cash = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _cash.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    final a = parseMoney(_amount.text);
    final c = _cash.text.trim().isEmpty ? a : parseMoney(_cash.text);
    if (a == null || a <= 0 || c == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    final mv = await store.addMove(
      walletId: widget.wallet.id,
      kind: widget.kind,
      amountMinor: a,
      cashMinor: c,
      note: _note.text,
    );
    navigator.pop(mv != null);
  }

  @override
  Widget build(BuildContext context) {
    final topUp = widget.kind == MoveKind.topUp;
    return AlertDialog(
      title: Text('${widget.kind.label} · ${widget.wallet.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoneyField(
              key: const Key('move-amount'),
              controller: _amount,
              label: topUp ? 'Float added to the wallet' : 'Amount credited',
              currency: widget.currency,
            ),
            if (topUp) ...[
              const SizedBox(height: 12),
              MoneyField(
                key: const Key('move-cash'),
                controller: _cash,
                label: 'Cash you paid (blank = same)',
                currency: widget.currency,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _MatchDialog extends StatefulWidget {
  const _MatchDialog({required this.wallet, required this.currency});

  final Wallet wallet;
  final Currency currency;

  @override
  State<_MatchDialog> createState() => _MatchDialogState();
}

class _MatchDialogState extends State<_MatchDialog> {
  final _actual = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _actual.dispose();
    super.dispose();
  }

  Future<void> _match() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    final a = parseMoney(_actual.text);
    if (a == null) {
      setState(() => _error = 'Enter the balance shown.');
      return;
    }
    navigator.pop(await store.reconcile(widget.wallet.id, a));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Match ${widget.wallet.name}'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Type the balance your loading app or SIM shows now. The book '
            'records the difference as a correction.',
          ),
          const SizedBox(height: 12),
          MoneyField(
            key: const Key('match-amount'),
            controller: _actual,
            label: 'Balance the app shows',
            currency: widget.currency,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _match, child: const Text('Match')),
    ],
  );
}
