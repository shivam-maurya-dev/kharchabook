import 'package:flutter/material.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/ui_patterns.dart';
import '../widgets/swipe_actions.dart';
import 'package:intl/intl.dart';
import 'add_transaction_screen.dart';

enum SortBy { newest, oldest, amountHigh, amountLow }

class HistoryScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback? onMenu;
  const HistoryScreen({super.key, required this.state, this.onMenu});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';
  TxnType? _type;
  String? _category;
  SortBy _sort = SortBy.newest;
  DateRangeSelection _range = DateRangeSelection.all;

  List<Txn> get _filtered {
    var list = widget.state.txns.where((t) {
      if (!_range.contains(t.date, widget.state.now)) return false;
      final q = _query.toLowerCase();
      final matchesQuery = q.isEmpty ||
          t.category.toLowerCase().contains(q) ||
          t.note.toLowerCase().contains(q) ||
          t.wallet.toLowerCase().contains(q) ||
          t.payee.toLowerCase().contains(q) ||
          t.tags.toLowerCase().contains(q) ||
          t.amount.toString().contains(q);
      final matchesType = _type == null || t.type == _type;
      final matchesCategory = _category == null || t.category == _category;
      return matchesQuery && matchesType && matchesCategory;
    }).toList();
    switch (_sort) {
      case SortBy.newest:
        list.sort((a, b) => b.date.compareTo(a.date));
      case SortBy.oldest:
        list.sort((a, b) => a.date.compareTo(b.date));
      case SortBy.amountHigh:
        list.sort((a, b) => b.amount.compareTo(a.amount));
      case SortBy.amountLow:
        list.sort((a, b) => a.amount.compareTo(b.amount));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        widget.state.txns.map((t) => t.category).toSet().toList()..sort();
    final list = _filtered;
    return Scaffold(
      appBar: AppBar(
          leading: MenuButton(onPressed: widget.onMenu),
          title: Text(widget.state.t('history'))),
      body: widget.state.loading
          ? const HistorySkeleton()
          : Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search amount, payee, tag, category, note...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DateRangeFilter(
              value: _range,
              now: widget.state.now,
              onChanged: (v) => setState(() => _range = v),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _type == null,
                  onSelected: (_) => setState(() => _type = null),
                ),
                const SizedBox(width: 8),
                for (final t in TxnType.values) ...[
                  ChoiceChip(
                    label: Text(t.name),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
                  const SizedBox(width: 8),
                ],
                DropdownButton<String?>(
                  value: _category,
                  hint: const Text('Category'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All categories')),
                    ...categories.map(
                        (c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                ),
                const SizedBox(width: 8),
                DropdownButton<SortBy>(
                  value: _sort,
                  items: const [
                    DropdownMenuItem(value: SortBy.newest, child: Text('Newest')),
                    DropdownMenuItem(value: SortBy.oldest, child: Text('Oldest')),
                    DropdownMenuItem(
                        value: SortBy.amountHigh, child: Text('Amount ↓')),
                    DropdownMenuItem(
                        value: SortBy.amountLow, child: Text('Amount ↑')),
                  ],
                  onChanged: (v) => setState(() => _sort = v!),
                ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'Nothing found',
                  subtitle: 'Try a different search or filter.')
              : ListView.builder(
                  padding: EdgeInsets.only(
                      bottom: bottomClearance(context, tabBar: true)),
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final t = list[i];
                    void openEdit() => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => AddTransactionScreen(
                                  state: widget.state, existing: t)),
                        );
                    final scheme = Theme.of(context).colorScheme;
                    return SwipeActionRow(
                      key: ValueKey('txn-${t.id}'),
                      actions: [
                        SwipeAction(
                          icon: Icons.visibility_outlined,
                          label: 'View',
                          background: scheme.secondaryContainer,
                          foreground: scheme.onSecondaryContainer,
                          onTap: () => _showDetail(t),
                        ),
                        SwipeAction(
                          icon: Icons.edit_outlined,
                          label: 'Edit',
                          background: scheme.primaryContainer,
                          foreground: scheme.onPrimaryContainer,
                          onTap: openEdit,
                        ),
                        SwipeAction(
                          icon: Icons.delete_outline,
                          label: 'Delete',
                          background: scheme.errorContainer,
                          foreground: scheme.onErrorContainer,
                          onTap: () => _delete(t),
                        ),
                      ],
                      child: TxnTile(
                        txn: t,
                        money: widget.state.money,
                        onTap: () => _showDetail(t),
                      ),
                    );
                  },
                ),
        ),
          ]),
    );
  }

  Future<void> _delete(Txn t) async {
    final ok = await confirmDialog(context, 'Delete transaction?',
        '${t.category} • ${widget.state.money(t.amount)}\nYou can undo for a few seconds.');
    if (!ok || !mounted) return;
    await widget.state.deleteTxn(t.id!);
    if (mounted) {
      showUndoToast(context, 'Transaction deleted',
          () => widget.state.saveTxn(Txn(
                amount: t.amount, category: t.category, type: t.type,
                date: t.date, note: t.note, paymentMode: t.paymentMode,
                wallet: t.wallet, toWallet: t.toWallet,
                isRecurring: t.isRecurring, recurrence: t.recurrence,
                attachmentPath: t.attachmentPath,
                recurringParentId: t.recurringParentId, payee: t.payee,
                tags: t.tags, utr: t.utr, vpa: t.vpa, gstin: t.gstin,
                source: t.source, imageHash: t.imageHash,
              )));
    }
  }

  void _showDetail(Txn t) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(c).size.height * 0.9),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                20, 4, 20, MediaQuery.paddingOf(c).bottom + 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
            Appear(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [scheme.primaryContainer, scheme.secondaryContainer],
                  ),
                  boxShadow: [
                    BoxShadow(
                        color: scheme.primary.withValues(alpha: .35),
                        blurRadius: 24,
                        offset: const Offset(0, 12)),
                  ],
                ),
                child: Column(children: [
                  Text(t.type == TxnType.transfer
                      ? '${t.wallet} → ${t.toWallet}'
                      : t.category,
                      style: Theme.of(c).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                      '${t.type == TxnType.income ? '+' : t.type == TxnType.expense ? '-' : ''}${widget.state.money(t.amount)}',
                      style: Theme.of(c).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold)),
                  Text(DateFormat('dd MMM yyyy, hh:mm a').format(t.date)),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            for (final (i, row) in <(String, String)>[
              ('Type', t.type.name),
              if (t.type == TxnType.transfer) ...[
                ('From wallet', t.wallet),
                if (t.toWallet.isNotEmpty) ('To wallet', t.toWallet),
              ] else
                (t.type == TxnType.income ? 'Received in' : 'Paid from',
                    t.wallet),
              if (t.payee.isNotEmpty) ('Payee', t.payee),
              if (t.note.isNotEmpty) ('Note', t.note),
              if (t.tags.isNotEmpty) ('Tags', t.tags),
              if (t.isRecurring) ('Recurring', t.recurrence),
              if (t.utr.isNotEmpty) ('UTR', t.utr),
            ].indexed)
              Appear(
                index: i + 1,
                child: ListTile(
                  dense: true,
                  title: Text(row.$1),
                  trailing: Text(row.$2,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                  onPressed: () {
                    Navigator.pop(c);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => AddTransactionScreen(
                                state: widget.state, existing: t)));
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                  onPressed: () {
                    Navigator.pop(c);
                    _delete(t);
                  },
                ),
              ),
            ]),
            ]),
          ),
        ),
      ),
    );
  }
}
