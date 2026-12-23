import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/validators.dart';
import '../../domain/category.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';

class AddTransactionScreen extends StatefulWidget {
  final AppState state;
  final Txn? existing;
  const AddTransactionScreen({super.key, required this.state, this.existing});
  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _form = GlobalKey<FormState>();
  late final _amount =
      TextEditingController(text: widget.existing?.amount.toString() ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late TxnType _type = widget.existing?.type ?? TxnType.expense;
  late String _category = widget.existing?.category ?? 'Food';
  late String _wallet = widget.existing?.wallet ?? 'Cash';
  late String _toWallet = widget.existing?.toWallet ?? 'Bank';
  late String _mode = widget.existing?.paymentMode ?? 'Cash';
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late bool _recurring = widget.existing?.isRecurring ?? false;
  late String _recurrence = widget.existing?.recurrence ?? 'monthly';

  List<String> get _categories {
    final base = (_type == TxnType.income ? incomeCategories : expenseCategories)
        .map((c) => c.name)
        .toList();
    return [...base, ...widget.state.customCategories];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Category name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('Add')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await widget.state.addCustomCategory(name);
      setState(() => _category = name);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_type == TxnType.transfer && _wallet == _toWallet) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('From and To wallet must be different')));
      return;
    }
    await widget.state.saveTxn(Txn(
      id: widget.existing?.id,
      amount: double.parse(_amount.text.trim()),
      category: _type == TxnType.transfer ? 'Transfer' : _category,
      type: _type,
      date: _date,
      note: _note.text.trim(),
      paymentMode: _mode,
      wallet: _wallet,
      toWallet: _type == TxnType.transfer ? _toWallet : '',
      isRecurring: _recurring,
      recurrence: _recurring ? _recurrence : 'none',
    ));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final walletNames = widget.state.wallets.map((w) => w.name).toList();
    if (!walletNames.contains(_wallet) && walletNames.isNotEmpty) {
      _wallet = walletNames.first;
    }
    if (!_categories.contains(_category) && _type != TxnType.transfer) {
      _category = _categories.first;
    }
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.existing == null
              ? 'Add Transaction'
              : 'Edit Transaction')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<TxnType>(
            segments: const [
              ButtonSegment(value: TxnType.expense, label: Text('Expense')),
              ButtonSegment(value: TxnType.income, label: Text('Income')),
              ButtonSegment(value: TxnType.transfer, label: Text('Transfer')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: Validators.amount,
            decoration: InputDecoration(
              labelText: 'Amount (${widget.state.currency.symbol})',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          if (_type != TxnType.transfer) ...[
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(
                  labelText: 'Category', border: OutlineInputBorder()),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v!),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _addCategory,
                icon: const Icon(Icons.add),
                label: const Text('Custom category'),
              ),
            ),
          ],
          DropdownButtonFormField<String>(
            value: _wallet,
            decoration: InputDecoration(
                labelText: _type == TxnType.transfer ? 'From wallet' : 'Wallet',
                border: const OutlineInputBorder()),
            items: walletNames
                .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                .toList(),
            onChanged: (v) => setState(() => _wallet = v!),
          ),
          if (_type == TxnType.transfer) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: walletNames.contains(_toWallet)
                  ? _toWallet
                  : walletNames.last,
              decoration: const InputDecoration(
                  labelText: 'To wallet', border: OutlineInputBorder()),
              items: walletNames
                  .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                  .toList(),
              onChanged: (v) => setState(() => _toWallet = v!),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _mode,
            decoration: const InputDecoration(
                labelText: 'Payment mode', border: OutlineInputBorder()),
            items: const ['Cash', 'UPI', 'Card', 'Bank']
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (v) => setState(() => _mode = v!),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(DateFormat('dd MMM yyyy').format(_date)),
            trailing: const Icon(Icons.edit),
            onTap: _pickDate,
          ),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Note (optional)', border: OutlineInputBorder()),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Recurring transaction'),
            value: _recurring,
            onChanged: (v) => setState(() => _recurring = v),
          ),
          if (_recurring)
            DropdownButtonFormField<String>(
              value: _recurrence,
              decoration: const InputDecoration(
                  labelText: 'Repeat', border: OutlineInputBorder()),
              items: const ['daily', 'weekly', 'monthly', 'yearly']
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) => setState(() => _recurrence = v!),
            ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ]),
      ),
    );
  }
}
