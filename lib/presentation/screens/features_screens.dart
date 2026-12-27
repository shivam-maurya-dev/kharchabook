import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/feature_logic.dart';
import '../../data/settings_service.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/swipe_actions.dart';
import 'add_transaction_screen.dart';

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
String _str(Object? v) => (v ?? '').toString();
List<String> _csv(Object? v) =>
    _str(v).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

Future<Map<String, String>?> _form(
    BuildContext context, String title, List<(String, String, bool)> fields,
    [Map<String, String> initial = const {}]) async {
  final controllers = {
    for (final f in fields) f.$1: TextEditingController(text: initial[f.$1] ?? '')
  };
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: controllers[f.$1],
                keyboardType:
                    f.$3 ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(
                    labelText: f.$2, border: const OutlineInputBorder()),
              ),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
              c, {for (final e in controllers.entries) e.key: e.value.text.trim()}),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  for (final c in controllers.values) {
    c.dispose();
  }
  return result;
}

String _fmtNum(Object? v) {
  final n = _num(v);
  return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
}

String _fmtDate(Object? v) {
  final d = DateTime.tryParse(_str(v));
  return d == null ? _str(v) : DateFormat('dd MMM yyyy').format(d);
}

/// Edit a feature row via [_form] pre-filled from [r]; [convert] maps the
/// form values to column updates. id/date/other columns are preserved.
Future<void> _editRow(
  BuildContext context,
  AppState state,
  String table,
  String title,
  List<(String, String, bool)> fields,
  Map<String, Object?> r,
  Map<String, Object?> Function(Map<String, String>) convert, [
  Map<String, String> initialOverride = const {},
]) async {
  final initial = <String, String>{
    for (final f in fields) f.$1: f.$3 ? _fmtNum(r[f.$1]) : _str(r[f.$1]),
    ...initialOverride,
  };
  final f = await _form(context, title, fields, initial);
  if (f == null) return;
  await state.updateFeatureRow(table, {...r, ...convert(f)});
  if (context.mounted) AppToast.success(context, '$title updated');
}

/// Confirm, delete a feature row, and offer Undo (re-adds it without id).
Future<void> _deleteRow(BuildContext context, AppState state, String table,
    Map<String, Object?> r, String label) async {
  final ok = await confirmDialog(context, 'Delete $label?',
      'This will be removed. You can undo for a few seconds.');
  if (!ok || !context.mounted) return;
  await state.deleteFeatureRow(table, r['id'] as int);
  if (context.mounted) {
    showUndoToast(context, '$label deleted',
        () async => state.addFeatureRow(table, {...r}..remove('id')));
  }
}

/// 4) Udhaar ledger
class UdhaarScreen extends StatelessWidget {
  final AppState state;
  const UdhaarScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    final rows = state.features['udhaar'] ?? [];
    final people = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      people.putIfAbsent(_str(r['person']), () => []).add(r);
    }
    return Scaffold(
      appBar: AppBar(title: Text(state.t('udhaar'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add'),
        onPressed: () async {
          final f = await _form(context, 'Udhaar entry', [
            ('person', 'Person name', false),
            ('amount', 'Amount', true),
            ('lent', 'Lent? (yes = I gave, no = I took)', false),
            ('note', 'Note', false),
          ]);
          if (f == null || f['person']!.isEmpty) return;
          await state.addFeatureRow('people', {'name': f['person']});
          await state.addFeatureRow('udhaar', {
            'person': f['person'],
            'lent': f['lent']!.toLowerCase().startsWith('n') ? 0 : 1,
            'amount': double.tryParse(f['amount']!) ?? 0,
            'repaid': 0,
            'date': DateTime.now().toIso8601String(),
            'note': f['note'],
          });
          if (context.mounted) {
            AppToast.success(context, 'Udhaar entry added');
          }
        },
      ),
      body: people.isEmpty
          ? const EmptyState(
              icon: Icons.people_outline,
              title: 'No udhaar yet',
              subtitle: 'Add money you gave or took from someone.')
          : ListView(padding: EdgeInsets.only(bottom: bottomClearance(context) + 64), children: [
              for (final entry in people.entries) ...[
                Builder(builder: (context) {
                  final bal = FeatureLogic.udhaarBalance(entry.value
                      .map((r) => (
                            lent: r['lent'] == 1,
                            amount: _num(r['amount']),
                            repaid: _num(r['repaid'])
                          ))
                      .toList());
                  Future<void> editPerson() async {
                    final f = await _form(context, 'Edit person',
                        [('person', 'Person name', false)],
                        {'person': entry.key});
                    final name = f?['person'] ?? '';
                    if (name.isEmpty || name == entry.key) return;
                    for (final r in entry.value) {
                      await state.updateFeatureRow(
                          'udhaar', {...r, 'person': name});
                    }
                    for (final p in state.features['people'] ?? []) {
                      if (_str(p['name']) == entry.key) {
                        await state.updateFeatureRow(
                            'people', {...p, 'name': name});
                      }
                    }
                  }

                  Future<void> deletePerson() async {
                    final ok = await confirmDialog(
                        context,
                        'Delete ${entry.key}?',
                        'All ${entry.value.length} udhaar entries for ${entry.key} will be removed. You can undo for a few seconds.');
                    if (!ok || !context.mounted) return;
                    final snapshot = [for (final r in entry.value) {...r}];
                    for (final r in snapshot) {
                      await state.deleteFeatureRow(
                          'udhaar', r['id'] as int);
                    }
                    if (context.mounted) {
                      showUndoToast(
                          context, '${entry.key} deleted', () async {
                        for (final r in snapshot) {
                          await state.addFeatureRow(
                              'udhaar', {...r}..remove('id'));
                        }
                      });
                    }
                  }

                  void viewPerson() {
                    final gave = entry.value
                        .where((r) => r['lent'] == 1)
                        .fold(0.0, (s, r) => s + _num(r['amount']));
                    final took = entry.value
                        .where((r) => r['lent'] != 1)
                        .fold(0.0, (s, r) => s + _num(r['amount']));
                    final repaid = entry.value
                        .fold(0.0, (s, r) => s + _num(r['repaid']));
                    showDetailSheet(context,
                        title: entry.key,
                        subtitle: bal >= 0
                            ? 'Will give you ${state.money(bal)}'
                            : 'You will give ${state.money(-bal)}',
                        rows: [
                          ('Balance', state.money(bal.abs())),
                          ('Total gave', state.money(gave)),
                          ('Total took', state.money(took)),
                          ('Total repaid', state.money(repaid)),
                          ('Entries', '${entry.value.length}'),
                          for (final r in entry.value)
                            (
                              '${r['lent'] == 1 ? 'Gave' : 'Took'} • ${_fmtDate(r['date'])}',
                              '${state.money(_num(r['amount']))} (repaid ${state.money(_num(r['repaid']))})'
                            ),
                        ],
                        onEdit: editPerson,
                        onDelete: deletePerson);
                  }

                  return SwipeActionRow(
                    key: ValueKey('udhaar-person-${entry.key}'),
                    actions: viewEditDeleteActions(context,
                        onView: viewPerson,
                        onEdit: editPerson,
                        onDelete: deletePerson),
                    child: ListTile(
                    leading: CircleAvatar(
                        child: Text(entry.key.isEmpty
                            ? '?'
                            : entry.key[0].toUpperCase())),
                    title: Text(entry.key),
                    subtitle: Text(bal >= 0
                        ? 'Will give you ${state.money(bal)}'
                        : 'You will give ${state.money(-bal)}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'repay') {
                          final f = await _form(context, 'Repayment',
                              [('amount', 'Amount repaid', true)]);
                          final amt = double.tryParse(f?['amount'] ?? '') ?? 0;
                          var left = amt;
                          for (final r in entry.value.reversed) {
                            if (left <= 0) break;
                            final due = _num(r['amount']) - _num(r['repaid']);
                            final add = left < due ? left : due;
                            if (add > 0) {
                              await state.updateFeatureRow('udhaar',
                                  {...r, 'repaid': _num(r['repaid']) + add});
                              left -= add;
                            }
                          }
                        } else if (v == 'whatsapp') {
                          await Share.share(
                              'Hi ${entry.key}, udhaar hisab: ${bal >= 0 ? 'you will give me ${state.moneyRaw(bal)}' : 'I will give you ${state.moneyRaw(-bal)}'}. - via KharchaBook');
                        } else if (v == 'upi') {
                          final upi = await SettingsService.upiId();
                          if (upi.isEmpty) {
                            if (context.mounted) {
                              showErrorToast(context,
                                  'Set your UPI ID in Settings first');
                            }
                            return;
                          }
                          final link = FeatureLogic.upiSettleLink(
                              upiId: upi, name: 'KharchaBook', amount: bal.abs());
                          await Share.share('Pay udhaar: $link');
                          await launchUrl(Uri.parse(link),
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'repay', child: Text('Record repayment')),
                        PopupMenuItem(value: 'whatsapp', child: Text('Share on WhatsApp')),
                        PopupMenuItem(value: 'upi', child: Text('UPI settle link')),
                      ],
                    ),
                    ),
                  );
                }),
                for (final r in entry.value)
                  Builder(builder: (context) {
                    void edit() => _editRow(
                        context,
                        state,
                        'udhaar',
                        'Edit udhaar entry',
                        [
                          ('person', 'Person name', false),
                          ('amount', 'Amount', true),
                          ('lent', 'Lent? (yes = I gave, no = I took)', false),
                          ('note', 'Note', false),
                        ],
                        r,
                        (f) => {
                              'person': f['person'],
                              'lent': f['lent']!
                                      .toLowerCase()
                                      .startsWith('n')
                                  ? 0
                                  : 1,
                              'amount': double.tryParse(f['amount']!) ?? 0,
                              'note': f['note'],
                            },
                        {'lent': r['lent'] == 1 ? 'yes' : 'no'});
                    void del() =>
                        _deleteRow(context, state, 'udhaar', r, 'Udhaar entry');
                    void view() => showDetailSheet(context,
                        title:
                            '${r['lent'] == 1 ? 'Gave' : 'Took'} ${state.money(_num(r['amount']))}',
                        subtitle: _str(r['person']),
                        rows: [
                          ('Person', _str(r['person'])),
                          ('Type', r['lent'] == 1 ? 'I gave' : 'I took'),
                          ('Amount', state.money(_num(r['amount']))),
                          ('Repaid', state.money(_num(r['repaid']))),
                          (
                            'Remaining',
                            state.money(_num(r['amount']) - _num(r['repaid']))
                          ),
                          ('Date', _fmtDate(r['date'])),
                          if (_str(r['note']).isNotEmpty)
                            ('Note', _str(r['note'])),
                        ],
                        onEdit: edit,
                        onDelete: del);
                    return SwipeActionRow(
                      key: ValueKey('udhaar-${r['id']}'),
                      actions: viewEditDeleteActions(context,
                          onView: view, onEdit: edit, onDelete: del),
                      child: ListTile(
                        dense: true,
                        title: Text(
                            '${r['lent'] == 1 ? 'Gave' : 'Took'} ${state.money(_num(r['amount']))}'),
                        subtitle: Text(
                            'Repaid ${state.money(_num(r['repaid']))} • ${_str(r['note'])}'),
                      ),
                    );
                  }),
              ],
              const SizedBox(height: 80),
            ]),
    );
  }
}

/// 5) Split expense
class SplitScreen extends StatelessWidget {
  final AppState state;
  const SplitScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    final groups = state.features['split_groups'] ?? [];
    final expenses = state.features['split_expenses'] ?? [];
    final balances = FeatureLogic.splitBalances(expenses
        .map((r) => (
              paidBy: _str(r['paidBy']),
              amount: _num(r['amount']),
              participants: _csv(r['participants']),
              settled: _csv(r['settled']).toSet(),
            ))
        .toList());
    final transfers = FeatureLogic.simplifyDebts(balances);
    return Scaffold(
      appBar: AppBar(title: Text(state.t('split'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Split expense'),
        onPressed: () async {
          final f = await _form(context, 'Split expense', [
            ('title', 'What (e.g. Dinner)', false),
            ('amount', 'Total amount', true),
            ('paidBy', 'Who paid', false),
            ('participants', 'People (comma separated, include payer)', false),
            ('group', 'Group name (optional)', false),
          ]);
          if (f == null) return;
          if (f['group']!.isNotEmpty) {
            await state.addFeatureRow('split_groups',
                {'name': f['group'], 'members': f['participants']});
          }
          await state.addFeatureRow('split_expenses', {
            'title': f['title'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'paidBy': f['paidBy'],
            'participants': f['participants'],
            'settled': '',
            'date': DateTime.now().toIso8601String(),
          });
          if (context.mounted) {
            AppToast.success(context, 'Split expense added');
          }
        },
      ),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context) + 64), children: [
        if (groups.isNotEmpty) ...[
          Text('Groups', style: Theme.of(context).textTheme.titleMedium),
          for (final g in groups)
            Builder(builder: (context) {
              void edit() => _editRow(
                  context,
                  state,
                  'split_groups',
                  'Edit group',
                  [
                    ('name', 'Group name', false),
                    ('members', 'Members (comma separated)', false),
                  ],
                  g,
                  (f) => {'name': f['name'], 'members': f['members']});
              void del() =>
                  _deleteRow(context, state, 'split_groups', g, 'Group');
              void view() => showDetailSheet(context,
                  title: _str(g['name']),
                  subtitle: 'Split group',
                  rows: [
                    ('Name', _str(g['name'])),
                    ('Members', _str(g['members'])),
                    ('Member count', '${_csv(g['members']).length}'),
                  ],
                  onEdit: edit,
                  onDelete: del);
              return SwipeActionRow(
                key: ValueKey('split-group-${g['id']}'),
                actions: viewEditDeleteActions(context,
                    onView: view, onEdit: edit, onDelete: del),
                child: ListTile(
                  leading: const Icon(Icons.group_outlined),
                  title: Text(_str(g['name'])),
                  subtitle: Text(_str(g['members'])),
                ),
              );
            }),
        ],
        const SizedBox(height: 8),
        Text('Who owes whom', style: Theme.of(context).textTheme.titleMedium),
        if (transfers.isEmpty)
          const ListTile(title: Text('All settled 🎉'))
        else
          for (final t in transfers)
            ListTile(
              leading: const Icon(Icons.arrow_forward),
              title: Text('${t.from} → ${t.to}'),
              trailing: Text(state.money(t.amount),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                // settle: mark from-person settled in expenses paid by to-person
                for (final r in expenses.where((r) => _str(r['paidBy']) == t.to)) {
                  final settled = _csv(r['settled']).toSet()..add(t.from);
                  await state.updateFeatureRow(
                      'split_expenses', {...r, 'settled': settled.join(',')});
                }
              },
              subtitle: const Text('Tap when paid (settle up)'),
            ),
        const Divider(),
        Text('Expenses', style: Theme.of(context).textTheme.titleMedium),
        for (final r in expenses)
          Builder(builder: (context) {
            void edit() => _editRow(
                context,
                state,
                'split_expenses',
                'Edit split expense',
                [
                  ('title', 'What (e.g. Dinner)', false),
                  ('amount', 'Total amount', true),
                  ('paidBy', 'Who paid', false),
                  ('participants',
                      'People (comma separated, include payer)', false),
                ],
                r,
                (f) => {
                      'title': f['title'],
                      'amount': double.tryParse(f['amount']!) ?? 0,
                      'paidBy': f['paidBy'],
                      'participants': f['participants'],
                    });
            void del() => _deleteRow(
                context, state, 'split_expenses', r, 'Split expense');
            void view() {
              final people = _csv(r['participants']);
              showDetailSheet(context,
                  title: _str(r['title']),
                  subtitle: state.money(_num(r['amount'])),
                  rows: [
                    ('Title', _str(r['title'])),
                    ('Total amount', state.money(_num(r['amount']))),
                    ('Paid by', _str(r['paidBy'])),
                    ('Participants', _str(r['participants'])),
                    if (people.isNotEmpty)
                      (
                        'Per person',
                        state.money(_num(r['amount']) / people.length)
                      ),
                    (
                      'Settled',
                      _str(r['settled']).isEmpty
                          ? 'Nobody yet'
                          : _str(r['settled'])
                    ),
                    ('Date', _fmtDate(r['date'])),
                  ],
                  onEdit: edit,
                  onDelete: del);
            }

            return SwipeActionRow(
              key: ValueKey('split-expense-${r['id']}'),
              actions: viewEditDeleteActions(context,
                  onView: view, onEdit: edit, onDelete: del),
              child: ListTile(
                title:
                    Text('${_str(r['title'])} • ${state.money(_num(r['amount']))}'),
                subtitle: Text(
                    'Paid by ${_str(r['paidBy'])} • ${_str(r['participants'])}'),
              ),
            );
          }),
        const SizedBox(height: 80),
      ]),
    );
  }
}

/// 7) Cards / EMI / subscriptions / net worth
class CardsScreen extends StatelessWidget {
  final AppState state;
  const CardsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    final cards = state.features['cards'] ?? [];
    final emis = state.features['emis'] ?? [];
    final subs = state.features['subscriptions'] ?? [];
    final udhaar = state.features['udhaar'] ?? [];
    final cardDue = cards.fold(0.0, (s, r) => s + _num(r['dueAmount']));
    final emiLeft = emis.fold(
        0.0,
        (s, r) =>
            s +
            FeatureLogic.emiLeft(_num(r['monthly']),
                (r['totalMonths'] as num?)?.toInt() ?? 0,
                (r['paidMonths'] as num?)?.toInt() ?? 0));
    final borrowed = -FeatureLogic.udhaarBalance(udhaar
        .map((r) => (
              lent: r['lent'] == 1,
              amount: _num(r['amount']),
              repaid: _num(r['repaid'])
            ))
        .toList());
    final net = FeatureLogic.netWorth(
        assets: state.totalBalance,
        cardDue: cardDue,
        emiLeft: emiLeft,
        borrowed: borrowed > 0 ? borrowed : 0);
    Widget section(String title, IconData icon, VoidCallback onAdd,
            List<Widget> children) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            IconButton(icon: const Icon(Icons.add), onPressed: onAdd),
          ]),
          ...children,
          const Divider(),
        ]);
    return Scaffold(
      appBar: AppBar(title: Text(state.t('cardsEmi'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context) + 64), children: [
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Net worth (assets − card due − EMI left − borrowed)'),
              Text(state.money(net),
                  style: Theme.of(context).textTheme.headlineMedium),
              Text(
                  'Assets ${state.money(state.totalBalance)} • Card due ${state.money(cardDue)} • EMI left ${state.money(emiLeft)}'),
            ]),
          ),
        ),
        section('Credit cards', Icons.credit_card, () async {
          final f = await _form(context, 'Credit card', [
            ('name', 'Card name', false),
            ('limitAmount', 'Limit', true),
            ('dueAmount', 'Due amount', true),
            ('statementDay', 'Statement day (1-28)', true),
            ('dueDay', 'Due day (1-28)', true),
          ]);
          if (f == null) return;
          await state.addFeatureRow('cards', {
            'name': f['name'],
            'limitAmount': double.tryParse(f['limitAmount']!) ?? 0,
            'dueAmount': double.tryParse(f['dueAmount']!) ?? 0,
            'statementDay': int.tryParse(f['statementDay']!) ?? 1,
            'dueDay': int.tryParse(f['dueDay']!) ?? 1,
          });
          if (context.mounted) AppToast.success(context, 'Card added');
        }, [
          for (final r in cards)
            Builder(builder: (context) {
              void edit() => _editRow(
                  context,
                  state,
                  'cards',
                  'Edit credit card',
                  [
                    ('name', 'Card name', false),
                    ('limitAmount', 'Limit', true),
                    ('dueAmount', 'Due amount', true),
                    ('statementDay', 'Statement day (1-28)', true),
                    ('dueDay', 'Due day (1-28)', true),
                  ],
                  r,
                  (f) => {
                        'name': f['name'],
                        'limitAmount':
                            double.tryParse(f['limitAmount']!) ?? 0,
                        'dueAmount': double.tryParse(f['dueAmount']!) ?? 0,
                        'statementDay':
                            int.tryParse(f['statementDay']!) ?? 1,
                        'dueDay': int.tryParse(f['dueDay']!) ?? 1,
                      });
              void del() =>
                  _deleteRow(context, state, 'cards', r, 'Credit card');
              void view() => showDetailSheet(context,
                  title: _str(r['name']),
                  subtitle: 'Due ${state.money(_num(r['dueAmount']))}',
                  rows: [
                    ('Name', _str(r['name'])),
                    ('Limit', state.money(_num(r['limitAmount']))),
                    ('Due amount', state.money(_num(r['dueAmount']))),
                    (
                      'Available',
                      state.money(
                          _num(r['limitAmount']) - _num(r['dueAmount']))
                    ),
                    if (_num(r['limitAmount']) > 0)
                      (
                        'Used',
                        '${(_num(r['dueAmount']) / _num(r['limitAmount']) * 100).toStringAsFixed(0)}%'
                      ),
                    ('Statement day', '${r['statementDay']}'),
                    ('Due day', '${r['dueDay']}'),
                  ],
                  onEdit: edit,
                  onDelete: del);
              return SwipeActionRow(
                key: ValueKey('card-${r['id']}'),
                actions: viewEditDeleteActions(context,
                    onView: view, onEdit: edit, onDelete: del),
                child: ListTile(
                  title: Text(_str(r['name'])),
                  subtitle: Text(
                      'Due ${state.money(_num(r['dueAmount']))} of ${state.money(_num(r['limitAmount']))} • statement ${r['statementDay']}, due day ${r['dueDay']}'),
                  trailing: Text(state.money(_num(r['dueAmount'])),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            }),
        ]),
        section('EMI tracker', Icons.payments, () async {
          final f = await _form(context, 'EMI', [
            ('name', 'Name (e.g. Phone EMI)', false),
            ('monthly', 'Monthly EMI', true),
            ('totalMonths', 'Total months', true),
            ('paidMonths', 'Paid months', true),
            ('dueDay', 'Due day', true),
          ]);
          if (f == null) return;
          await state.addFeatureRow('emis', {
            'name': f['name'],
            'monthly': double.tryParse(f['monthly']!) ?? 0,
            'totalMonths': int.tryParse(f['totalMonths']!) ?? 0,
            'paidMonths': int.tryParse(f['paidMonths']!) ?? 0,
            'dueDay': int.tryParse(f['dueDay']!) ?? 1,
          });
          if (context.mounted) AppToast.success(context, 'EMI added');
        }, [
          for (final r in emis)
            Builder(builder: (context) {
              final total = (r['totalMonths'] as num?)?.toInt() ?? 0;
              final paid = (r['paidMonths'] as num?)?.toInt() ?? 0;
              final left =
                  FeatureLogic.emiLeft(_num(r['monthly']), total, paid);
              void edit() => _editRow(
                  context,
                  state,
                  'emis',
                  'Edit EMI',
                  [
                    ('name', 'Name (e.g. Phone EMI)', false),
                    ('monthly', 'Monthly EMI', true),
                    ('totalMonths', 'Total months', true),
                    ('paidMonths', 'Paid months', true),
                    ('dueDay', 'Due day', true),
                  ],
                  r,
                  (f) => {
                        'name': f['name'],
                        'monthly': double.tryParse(f['monthly']!) ?? 0,
                        'totalMonths': int.tryParse(f['totalMonths']!) ?? 0,
                        'paidMonths': int.tryParse(f['paidMonths']!) ?? 0,
                        'dueDay': int.tryParse(f['dueDay']!) ?? 1,
                      });
              void del() => _deleteRow(context, state, 'emis', r, 'EMI');
              void view() => showDetailSheet(context,
                  title: _str(r['name']),
                  subtitle:
                      '${state.money(_num(r['monthly']))}/month • left ${state.money(left)}',
                  rows: [
                    ('Name', _str(r['name'])),
                    ('Monthly EMI', state.money(_num(r['monthly']))),
                    ('Total months', '$total'),
                    ('Paid months', '$paid'),
                    ('Months left', '${total - paid < 0 ? 0 : total - paid}'),
                    ('Amount left', state.money(left)),
                    ('Due day', '${r['dueDay']}'),
                  ],
                  onEdit: edit,
                  onDelete: del);
              return SwipeActionRow(
                key: ValueKey('emi-${r['id']}'),
                actions: viewEditDeleteActions(context,
                    onView: view, onEdit: edit, onDelete: del),
                child: ListTile(
                  title: Text(_str(r['name'])),
                  subtitle: Text(
                      '${state.money(_num(r['monthly']))}/month • $paid/$total paid • left ${state.money(left)}'),
                  trailing: Text(state.money(left),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            }),
        ]),
        section('Subscriptions', Icons.subscriptions, () async {
          final f = await _form(context, 'Subscription', [
            ('name', 'Name (e.g. Netflix)', false),
            ('amount', 'Amount', true),
            ('cycle', 'Cycle (monthly/yearly)', false),
          ]);
          if (f == null) return;
          await state.addFeatureRow('subscriptions', {
            'name': f['name'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'cycle': f['cycle'],
            'nextDate': DateTime.now().toIso8601String(),
          });
          if (context.mounted) {
            AppToast.success(context, 'Subscription added');
          }
        }, [
          for (final r in subs)
            Builder(builder: (context) {
              void edit() => _editRow(
                  context,
                  state,
                  'subscriptions',
                  'Edit subscription',
                  [
                    ('name', 'Name (e.g. Netflix)', false),
                    ('amount', 'Amount', true),
                    ('cycle', 'Cycle (monthly/yearly)', false),
                  ],
                  r,
                  (f) => {
                        'name': f['name'],
                        'amount': double.tryParse(f['amount']!) ?? 0,
                        'cycle': f['cycle'],
                      });
              void del() => _deleteRow(
                  context, state, 'subscriptions', r, 'Subscription');
              void view() => showDetailSheet(context,
                  title: _str(r['name']),
                  subtitle:
                      '${state.money(_num(r['amount']))} • ${_str(r['cycle'])}',
                  rows: [
                    ('Name', _str(r['name'])),
                    ('Amount', state.money(_num(r['amount']))),
                    ('Cycle', _str(r['cycle'])),
                    ('Next date', _fmtDate(r['nextDate'])),
                  ],
                  onEdit: edit,
                  onDelete: del);
              return SwipeActionRow(
                key: ValueKey('subscription-${r['id']}'),
                actions: viewEditDeleteActions(context,
                    onView: view, onEdit: edit, onDelete: del),
                child: ListTile(
                  title: Text(_str(r['name'])),
                  subtitle: Text(
                      '${state.money(_num(r['amount']))} • ${_str(r['cycle'])}'),
                  trailing: Text(state.money(_num(r['amount'])),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            }),
        ]),
      ]),
    );
  }
}

/// 3) Calendar view
class CalendarScreen extends StatefulWidget {
  final AppState state;
  const CalendarScreen({super.key, required this.state});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    final state = widget.state;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday % 7;
    double dayExpense(int d) => state.txns
        .where((t) =>
            t.type == TxnType.expense &&
            t.date.year == _month.year &&
            t.date.month == _month.month &&
            t.date.day == d)
        .fold(0.0, (s, t) => s + t.amount);
    final selectedTxns = _selected == null
        ? <Txn>[]
        : state.txns
            .where((t) =>
                t.date.year == _selected!.year &&
                t.date.month == _selected!.month &&
                t.date.day == _selected!.day)
            .toList();
    return Scaffold(
      appBar: AppBar(title: Text(state.t('calendar'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context) + 64), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1))),
          Text(DateFormat('MMMM yyyy').format(_month),
              style: Theme.of(context).textTheme.titleMedium),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1))),
        ]),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < firstWeekday; i++) const SizedBox(),
            for (var d = 1; d <= days; d++)
              InkWell(
                onTap: () =>
                    setState(() => _selected = DateTime(_month.year, _month.month, d)),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: dayExpense(d) > 0
                        ? Colors.red.withValues(alpha: .12)
                        : null,
                    border: _selected?.day == d
                        ? Border.all(color: Theme.of(context).colorScheme.primary)
                        : null,
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$d', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (dayExpense(d) > 0)
                      Text(state.money(dayExpense(d)),
                          style: const TextStyle(fontSize: 9)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final t in selectedTxns)
          Builder(builder: (context) {
            void edit() => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          AddTransactionScreen(state: state, existing: t)),
                );
            Future<void> del() async {
              if (t.id == null) return;
              final ok = await confirmDialog(
                  context,
                  'Delete transaction?',
                  '${t.category} • ${state.money(t.amount)}\nYou can undo for a few seconds.');
              if (!ok || !context.mounted) return;
              await state.deleteTxn(t.id!);
              if (context.mounted) {
                showUndoToast(
                    context,
                    'Transaction deleted',
                    () => state.saveTxn(Txn(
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
            }

            void view() => showDetailSheet(context,
                title: t.type == TxnType.transfer
                    ? '${t.wallet} → ${t.toWallet}'
                    : t.category,
                subtitle:
                    '${t.type.name} • ${state.money(t.amount)}',
                rows: [
                  ('Amount', state.money(t.amount)),
                  ('Type', t.type.name),
                  ('Category', t.category),
                  ('Date', DateFormat('dd MMM yyyy').format(t.date)),
                  ('Paid from', t.wallet),
                  if (t.type == TxnType.transfer)
                    ('Received in', t.toWallet),
                  if (t.payee.isNotEmpty) ('Payee', t.payee),
                  if (t.note.isNotEmpty) ('Note', t.note),
                  if (t.tags.isNotEmpty) ('Tags', t.tags),
                  if (t.isRecurring) ('Recurring', t.recurrence),
                ],
                onEdit: edit,
                onDelete: del);
            return SwipeActionRow(
              key: ValueKey('calendar-txn-${t.id}'),
              actions: viewEditDeleteActions(context,
                  onView: view, onEdit: edit, onDelete: del),
              child: TxnTile(txn: t, money: state.money, onTap: view),
            );
          }),
      ]),
    );
  }
}

/// 2) Templates
class TemplatesScreen extends StatelessWidget {
  final AppState state;
  const TemplatesScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    final rows = state.features['templates'] ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(state.t('templates'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Template'),
        onPressed: () async {
          final f = await _form(context, 'Template', [
            ('name', 'Name (e.g. Chai)', false),
            ('amount', 'Amount', true),
            ('category', 'Category', false),
            ('payee', 'Payee', false),
            ('tags', 'Tags (comma separated)', false),
          ]);
          if (f == null) return;
          await state.addFeatureRow('templates', {
            'name': f['name'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'category': f['category']!.isEmpty ? 'Other' : f['category'],
            'type': 'expense',
            'note': f['name'],
            'payee': f['payee'],
            'tags': f['tags'],
            'wallet': state.wallets.isEmpty ? 'Cash' : state.wallets.first.name,
          });
          if (context.mounted) {
            AppToast.success(context, 'Template added');
          }
        },
      ),
      body: rows.isEmpty
          ? const EmptyState(
              icon: Icons.bookmark_border,
              title: 'No templates',
              subtitle: 'Save frequent expenses for 1-tap entry.')
          : ListView(padding: EdgeInsets.only(bottom: bottomClearance(context) + 64), children: [
              for (final r in rows)
                Builder(builder: (context) {
                  void edit() => _editRow(
                      context,
                      state,
                      'templates',
                      'Edit template',
                      [
                        ('name', 'Name (e.g. Chai)', false),
                        ('amount', 'Amount', true),
                        ('category', 'Category', false),
                        ('payee', 'Payee', false),
                        ('tags', 'Tags (comma separated)', false),
                      ],
                      r,
                      (f) => {
                            'name': f['name'],
                            'amount': double.tryParse(f['amount']!) ?? 0,
                            'category': f['category']!.isEmpty
                                ? 'Other'
                                : f['category'],
                            'note': f['name'],
                            'payee': f['payee'],
                            'tags': f['tags'],
                          });
                  void del() =>
                      _deleteRow(context, state, 'templates', r, 'Template');
                  void view() => showDetailSheet(context,
                      title: _str(r['name']),
                      subtitle: state.money(_num(r['amount'])),
                      rows: [
                        ('Name', _str(r['name'])),
                        ('Amount', state.money(_num(r['amount']))),
                        ('Category', _str(r['category'])),
                        ('Type', _str(r['type'])),
                        if (_str(r['payee']).isNotEmpty)
                          ('Payee', _str(r['payee'])),
                        if (_str(r['tags']).isNotEmpty)
                          ('Tags', _str(r['tags'])),
                        ('Wallet', _str(r['wallet'])),
                      ],
                      onEdit: edit,
                      onDelete: del);
                  return SwipeActionRow(
                    key: ValueKey('template-${r['id']}'),
                    actions: viewEditDeleteActions(context,
                        onView: view, onEdit: edit, onDelete: del),
                    child: ListTile(
                  leading: const Icon(Icons.bolt),
                  title: Text('${_str(r['name'])} • ${state.money(_num(r['amount']))}'),
                  subtitle: Text('${_str(r['category'])} • ${_str(r['payee'])}'),
                  trailing: Text(state.money(_num(r['amount'])),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () async {
                    await state.saveTxn(Txn(
                      amount: _num(r['amount']),
                      category: _str(r['category']),
                      type: TxnType.expense,
                      date: DateTime.now(),
                      note: _str(r['note']),
                      payee: _str(r['payee']),
                      tags: _str(r['tags']),
                      wallet: _str(r['wallet']).isEmpty ? 'Cash' : _str(r['wallet']),
                    ));
                    if (context.mounted) {
                      AppToast.success(
                          context, '${_str(r['name'])} added');
                    }
                  },
                    ),
                  );
                }),
            ]),
    );
  }
}
