import 'package:flutter/material.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass_tab_bar.dart';
import '../widgets/ui_patterns.dart';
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
  final _dismissedIds = <int>{}; // swiped away, delete in flight

  List<Txn> get _filtered {
    var list = widget.state.txns.where((t) => !_dismissedIds.contains(t.id)).where((t) {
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
                  padding: const EdgeInsets.only(
                      bottom: kLiquidGlassBarClearance + 16),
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
                    return Dismissible(
                      key: ValueKey('txn-${t.id}'),
                      // Swipe right: edit. Swipe left: delete (confirm + undo).
                      background: Container(
                        color: scheme.primaryContainer,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 20),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.edit_outlined,
                              color: scheme.onPrimaryContainer),
                          const SizedBox(width: 8),
                          Text('Edit',
                              style: TextStyle(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold)),
                        ]),
                      ),
                      secondaryBackground: Container(
                        color: scheme.errorContainer,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Delete',
                              style: TextStyle(
                                  color: scheme.onErrorContainer,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(width: 8),
                          Icon(Icons.delete_outline,
                              color: scheme.onErrorContainer),
                        ]),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          openEdit();
                          return false;
                        }
                        return confirmDialog(context, 'Delete transaction?',
                            'You can undo for a few seconds.');
                      },
                      onDismissed: (_) async {
                        setState(() => _dismissedIds.add(t.id!));
                        await widget.state.deleteTxn(t.id!);
                        if (context.mounted) {
                          showUndoSnackBar(
                              context,
                              'Transaction deleted',
                              () => widget.state.saveTxn(Txn(
                                    amount: t.amount,
                                    category: t.category,
                                    type: t.type,
                                    date: t.date,
                                    note: t.note,
                                    paymentMode: t.paymentMode,
                                    wallet: t.wallet,
                                    toWallet: t.toWallet,
                                    isRecurring: t.isRecurring,
                                    recurrence: t.recurrence,
                                    attachmentPath: t.attachmentPath,
                                    recurringParentId: t.recurringParentId,
                                    payee: t.payee,
                                    tags: t.tags,
                                    utr: t.utr,
                                    vpa: t.vpa,
                                    gstin: t.gstin,
                                    source: t.source,
                                    imageHash: t.imageHash,
                                  )));
                        }
                      },
                      child: TxnTile(
                        txn: t,
                        money: widget.state.money,
                        onTap: openEdit,
                      ),
                    );
                  },
                ),
        ),
          ]),
    );
  }
}
