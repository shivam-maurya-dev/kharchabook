import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../core/bill_parser.dart';
import '../../core/feature_logic.dart';
import '../../data/ocr_service.dart';
import '../../core/validators.dart';
import '../../domain/category.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import 'bill_review_screen.dart';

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
  late final _payee = TextEditingController(text: widget.existing?.payee ?? '');
  late final _tags = TextEditingController(text: widget.existing?.tags ?? '');
  late TxnType _type = widget.existing?.type ?? TxnType.expense;
  late String _category = widget.existing?.category ?? 'Food';
  late String _wallet = widget.existing?.wallet ?? 'Cash';
  late String _toWallet = widget.existing?.toWallet ?? 'Bank';
  late String _mode = widget.existing?.paymentMode ?? 'Cash';
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late bool _recurring = widget.existing?.isRecurring ?? false;
  late String _recurrence = widget.existing?.recurrence ?? 'monthly';
  late String _attachment = widget.existing?.attachmentPath ?? '';
  ParsedBill? _scanned; // last OCR result (confidence + duplicate keys)
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _payee.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 2000, imageQuality: 85);
      if (picked == null) return;
      // Copy into app storage so the photo survives gallery cleanup.
      final dest = await OcrService.copyToAttachments(picked.path);
      if (mounted) setState(() => _attachment = dest);
      await _runOcr(dest);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not attach photo: $e')));
      }
    }
  }

  /// OCR the attached bill/screenshot. New entries go through the review
  /// screen (confidence colours, duplicate + failed-payment warnings);
  /// editing an existing entry auto-fills in place instead.
  Future<void> _runOcr(String path) async {
    final parsed = await OcrService.scanImage(path);
    if (!mounted) return;
    if (parsed == null || parsed.rawText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Photo attached, but no text could be read. Fill amount manually.')));
      return;
    }
    final learned = widget.state.learnedBill(parsed);
    setState(() => _scanned = learned);
    if (widget.existing == null) {
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => BillReviewScreen(
                state: widget.state, parsed: learned, imagePath: path)),
      );
      if (saved == true && mounted) Navigator.pop(context);
      return;
    }
    // Editing: auto-fill only empty/default fields, keep user edits.
    if (learned.amount != null && _amount.text.trim().isEmpty) {
      _amount.text = learned.amount!.toStringAsFixed(2);
    }
    if (learned.merchant.isNotEmpty && _payee.text.trim().isEmpty) {
      _payee.text = learned.merchant;
    }
    if (learned.date != null) setState(() => _date = learned.date!);
    final suggestion = widget.state.categoryForBill(learned);
    if (suggestion.category != null) {
      setState(() => _category = suggestion.category!);
    }
    if (learned.paymentMode.isNotEmpty) {
      setState(() => _mode = learned.paymentMode);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(learned.kind == BillKind.upi
            ? '${learned.app} screenshot read: amount, payee and date filled'
            : 'Bill read: amount, shop and date filled')));
  }

  void _calculator() {
    final v = FeatureLogic.evalExpression(_amount.text);
    if (v != null) {
      setState(() => _amount.text = v.toStringAsFixed(2));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Type like 120+80 or 3*250, then tap =')));
    }
  }

  Future<void> _photoOptions() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Take photo of bill'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source != null) await _pickPhoto(source);
  }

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
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await widget.state.addCustomCategory(name);
      if (mounted) setState(() => _category = name);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_type == TxnType.transfer && _wallet == _toWallet) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('From and To wallet must be different')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.state.saveTxn(Txn(
      id: widget.existing?.id,
      amount: FeatureLogic.evalExpression(_amount.text.trim()) ?? double.parse(_amount.text.trim()),
      category: _type == TxnType.transfer ? 'Transfer' : _category,
      type: _type,
      date: _date,
      note: _note.text.trim(),
      paymentMode: _mode,
      wallet: _wallet,
      toWallet: _type == TxnType.transfer ? _toWallet : '',
      isRecurring: _recurring,
      recurrence: _recurring ? _recurrence : 'none',
      attachmentPath: _attachment,
      recurringParentId: widget.existing?.recurringParentId,
      payee: _payee.text.trim(),
      tags: _tags.text.trim(),
      utr: _scanned?.utr ?? widget.existing?.utr ?? '',
      vpa: _scanned?.vpa ?? widget.existing?.vpa ?? '',
      gstin: _scanned?.gstin ?? widget.existing?.gstin ?? '',
      source: _scanned == null
          ? (widget.existing?.source ?? 'manual')
          : (_scanned!.kind == BillKind.upi ? 'upi_screenshot' : 'receipt'),
      imageHash: _scanned?.imageHash ?? widget.existing?.imageHash ?? '',
      ));
      if (_type != TxnType.transfer && _payee.text.trim().isNotEmpty) {
        final savedAmount = FeatureLogic.evalExpression(_amount.text.trim()) ??
            double.tryParse(_amount.text.trim());
        AmountCandidate? picked;
        for (final c in _scanned?.amountCandidates ?? const <AmountCandidate>[]) {
          if (savedAmount != null && (c.value - savedAmount).abs() < 0.01) {
            picked = c;
            break;
          }
        }
        await widget.state.learnMerchant(
          merchant: _payee.text.trim(),
          category: _category,
          vpa: _scanned?.vpa ?? '',
          gstin: _scanned?.gstin ?? '',
          paymentMode: _mode,
          preferredAmountLabel:
              picked == null ? '' : BillParser.learnableAmountLabel(picked),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
              ? widget.state.t('addTransaction')
              : widget.state.t('editTransaction'))),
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
              labelText: '${widget.state.t('amount')} (${widget.state.currency.symbol}) — calculator: 120+80',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                  icon: const Icon(Icons.calculate), onPressed: _calculator),
            ),
          ),
          if ((widget.state.features['templates'] ?? []).isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final r in widget.state.features['templates']!)
                ActionChip(
                  avatar: const Icon(Icons.bolt, size: 16),
                  label: Text('${r['name']} ${r['amount']}'),
                  onPressed: () => setState(() {
                    _amount.text = '${r['amount']}';
                    _category = '${r['category']}';
                    _note.text = '${r['note']}';
                    _payee.text = '${r['payee'] ?? ''}';
                    _tags.text = '${r['tags'] ?? ''}';
                  }),
                ),
            ]),
          ],
          const SizedBox(height: 16),
          if (_type != TxnType.transfer) ...[
            DropdownButtonFormField<String>(
              value: _category,
              decoration: InputDecoration(
                  labelText: widget.state.t('category'), border: const OutlineInputBorder()),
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
                labelText: _type == TxnType.transfer ? 'From wallet' : widget.state.t('wallet'),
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
          Autocomplete<String>(
            optionsBuilder: (v) => widget.state.knownPayees
                .where((e) => e.toLowerCase().contains(v.text.toLowerCase())),
            onSelected: (v) => _payee.text = v,
            fieldViewBuilder: (c, controller, focus, onSubmit) {
              if (controller.text.isEmpty && _payee.text.isNotEmpty) {
                controller.text = _payee.text;
              }
              return TextField(
                controller: controller,
                focusNode: focus,
                onChanged: (v) => _payee.text = v,
                decoration: const InputDecoration(
                    labelText: 'Payee / person (optional)',
                    border: OutlineInputBorder()),
              );
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _tags,
            decoration: InputDecoration(
                labelText: 'Tags (comma separated) ${widget.state.knownTags.isEmpty ? '' : 'e.g. ${widget.state.knownTags.take(3).join(', ')}'}',
                border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Note (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          if (_attachment.isNotEmpty && File(_attachment).existsSync()) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(_attachment),
                  height: 180, width: double.infinity, fit: BoxFit.cover),
            ),
            Row(children: [
              TextButton.icon(
                onPressed: _photoOptions,
                icon: const Icon(Icons.photo_library),
                label: const Text('Change bill photo'),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _attachment = ''),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove'),
              ),
            ]),
          ] else
            OutlinedButton.icon(
              onPressed: _photoOptions,
              icon: const Icon(Icons.attach_file),
              label: const Text('Attach bill / UPI screenshot'),
            ),
          if (_scanned != null)
            Card(
              child: ListTile(
                leading: Icon(
                    _scanned!.kind == BillKind.upi
                        ? Icons.phone_android
                        : Icons.receipt_long,
                    color: _scanned!.overallConfidence >= 0.85
                        ? Colors.green
                        : _scanned!.overallConfidence >= 0.6
                            ? Colors.amber.shade700
                            : Colors.red),
                title: Text(_scanned!.kind == BillKind.upi
                    ? '${_scanned!.app} screenshot • ${_scanned!.status.name}'
                    : 'Shop bill read'),
                subtitle: Text([
                  if (_scanned!.merchant.isNotEmpty) _scanned!.merchant,
                  if (_scanned!.utr.isNotEmpty) 'UTR ${_scanned!.utr}',
                  if (_scanned!.gstin.isNotEmpty)
                    'GSTIN ${_scanned!.gstin}',
                  ..._scanned!.warnings,
                ].join('\n')),
              ),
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
          FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : widget.state.t('save'))),
        ]),
      ),
    );
  }
}
