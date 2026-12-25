import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/bill_parser.dart';
import '../../domain/category.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';

/// Review-before-save screen for a scanned bill / UPI screenshot.
/// Industry pattern: pre-fill everything, colour-code confidence
/// (green sure / amber check / red missing), warn on duplicates and
/// failed payments, never auto-save silently.
class BillReviewScreen extends StatefulWidget {
  final AppState state;
  final ParsedBill parsed;
  final String imagePath;
  final int? scanDraftId; // deleted after save
  const BillReviewScreen({
    super.key,
    required this.state,
    required this.parsed,
    required this.imagePath,
    this.scanDraftId,
  });
  @override
  State<BillReviewScreen> createState() => _BillReviewScreenState();
}

class _BillReviewScreenState extends State<BillReviewScreen> {
  // Apply the merchant's learned amount label before first display.
  late ParsedBill _bill = widget.state.learnedBill(widget.parsed);
  int? _pickedAmountIndex; // chip the user tapped, if any
  late final _amount = TextEditingController(
      text: _bill.amount?.toStringAsFixed(2) ?? '');
  late final _merchant = TextEditingController(text: _bill.merchant);
  late final _note = TextEditingController();
  late DateTime _date = _bill.date ?? DateTime.now();
  late bool _isIncome = _bill.isIncome;
  late String _category;
  late bool _categoryLearned;
  late String _wallet;
  late String _mode;
  bool _saveAnyway = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final suggestion = widget.state.categoryForBill(_bill);
    _categoryLearned = suggestion.learned;
    _category = suggestion.category ??
        (_isIncome ? 'Other Income' : 'Other');
    final wallets = widget.state.wallets.map((w) => w.name).toList();
    _wallet = _bill.kind == BillKind.upi && wallets.contains('UPI')
        ? 'UPI'
        : (wallets.isEmpty ? 'Cash' : wallets.first);
    _mode = _bill.paymentMode.isNotEmpty
        ? _bill.paymentMode
        : (_bill.kind == BillKind.upi ? 'UPI' : 'Cash');
    if (_bill.invoiceNo.isNotEmpty) _note.text = 'Bill ${_bill.invoiceNo}';
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    super.dispose();
  }

  Color _confColor(double c) =>
      c >= 0.85 ? Colors.green : c >= 0.6 ? Colors.amber.shade700 : Colors.red;
  String _confLabel(double c) =>
      c >= 0.85 ? 'sure' : c >= 0.6 ? 'check' : 'missing?';

  Widget _confChip(double c) => Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(
            c >= 0.85
                ? Icons.check_circle
                : c >= 0.6
                    ? Icons.help_outline
                    : Icons.error_outline,
            size: 16,
            color: _confColor(c)),
        label: Text(_confLabel(c),
            style: TextStyle(color: _confColor(c), fontSize: 12)),
      );

  List<String> get _categories {
    final base = (_isIncome ? incomeCategories : expenseCategories)
        .map((c) => c.name)
        .toList();
    return [...base, ...widget.state.customCategories];
  }

  /// Candidate whose label should be learned for the amount being saved:
  /// the tapped chip, else the candidate matching the confirmed amount.
  AmountCandidate? _candidateForAmount(double amount) {
    final candidates = _bill.amountCandidates;
    if (_pickedAmountIndex != null &&
        _pickedAmountIndex! < candidates.length &&
        (candidates[_pickedAmountIndex!].value - amount).abs() < 0.01) {
      return candidates[_pickedAmountIndex!];
    }
    for (final c in candidates) {
      if ((c.value - amount).abs() < 0.01) return c;
    }
    return null;
  }

  bool _isPicked(int index, AmountCandidate c) {
    if (_pickedAmountIndex != null) return _pickedAmountIndex == index;
    final current = double.tryParse(_amount.text.trim().replaceAll(',', ''));
    if (current == null || (c.value - current).abs() >= 0.01) return false;
    // Highlight only the first (best-ranked) chip with this value.
    return _bill.amountCandidates
            .indexWhere((x) => (x.value - current).abs() < 0.01) ==
        index;
  }

  void _reparseAs(BillKind kind) {
    final reparsed = widget.state.learnedBill(
        BillParser.parse(_bill.rawText, forceKind: kind)
            .copyWith(imageHash: _bill.imageHash));
    setState(() {
      _bill = reparsed;
      _pickedAmountIndex = null;
      _amount.text = reparsed.amount?.toStringAsFixed(2) ?? '';
      _merchant.text = reparsed.merchant;
      _date = reparsed.date ?? DateTime.now();
      _isIncome = reparsed.isIncome;
      final suggestion = widget.state.categoryForBill(reparsed);
      _categoryLearned = suggestion.learned;
      _category =
          suggestion.category ?? (_isIncome ? 'Other Income' : 'Other');
    });
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', ''));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid amount first')));
      return;
    }
    final dup = widget.state.duplicateForBill(
        _bill.copyWith(amount: amount, merchant: _merchant.text, date: _date));
    if (dup != null && !_saveAnyway) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(dup.hard ? 'Already logged?' : 'Possible duplicate'),
          content: Text('${dup.reason}\n\nSave this entry anyway?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Save anyway')),
          ],
        ),
      );
      if (proceed != true) return;
    }
    setState(() => _saving = true);
    try {
      final noteParts = [
        if (_note.text.trim().isNotEmpty) _note.text.trim(),
        if (_bill.status == PaymentStatus.pending) 'UPI pending',
        if (_bill.utr.isNotEmpty) 'UTR ${_bill.utr}',
      ];
      await widget.state.saveTxn(Txn(
        amount: amount,
        category: _category,
        type: _isIncome ? TxnType.income : TxnType.expense,
        date: _date,
        note: noteParts.join(' • '),
        paymentMode: _mode,
        wallet: _wallet,
        attachmentPath: widget.imagePath,
        payee: _merchant.text.trim(),
        utr: _bill.utr,
        vpa: _bill.vpa,
        gstin: _bill.gstin,
        source:
            _bill.kind == BillKind.upi ? 'upi_screenshot' : 'receipt',
        imageHash: _bill.imageHash,
      ));
      final picked = _candidateForAmount(amount);
      await widget.state.learnMerchant(
        merchant: _merchant.text.trim(),
        category: _category,
        vpa: _bill.vpa,
        gstin: _bill.gstin,
        paymentMode: _mode,
        // Remember which label the correct amount sat next to, so the
        // next bill from this merchant pre-selects that amount.
        preferredAmountLabel:
            picked == null ? '' : BillParser.learnableAmountLabel(picked),
      );
      if (widget.scanDraftId != null) {
        await widget.state.deleteFeatureRow('scan_drafts', widget.scanDraftId!);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not save: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failed = _bill.status == PaymentStatus.failed;
    final dup = widget.state.duplicateForBill(_bill);
    if (!_categories.contains(_category)) _category = _categories.last;
    return Scaffold(
      appBar: AppBar(title: const Text('Check bill details')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving || (failed && !_saveAnyway) ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Saving...' : 'Save entry'),
          ),
        ),
      ),
      body: ListView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.paddingOf(context).bottom + 32),
          children: [
        if (widget.imagePath.isNotEmpty &&
            File(widget.imagePath).existsSync())
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(File(widget.imagePath),
                height: 220, width: double.infinity, fit: BoxFit.contain),
          ),
        const SizedBox(height: 12),
        SegmentedButton<BillKind>(
          segments: const [
            ButtonSegment(
                value: BillKind.upi,
                icon: Icon(Icons.phone_android),
                label: Text('UPI screenshot')),
            ButtonSegment(
                value: BillKind.receipt,
                icon: Icon(Icons.receipt_long),
                label: Text('Shop bill')),
          ],
          selected: {_bill.kind},
          onSelectionChanged: (s) => _reparseAs(s.first),
        ),
        if (_bill.app.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Detected: ${_bill.app}'
                '${_bill.utr.isNotEmpty ? ' • UTR ${_bill.utr}' : ''}'
                '${_bill.vpa.isNotEmpty ? ' • ${_bill.vpa}' : ''}'
                '${_bill.gstin.isNotEmpty ? ' • GSTIN ${_bill.gstin}' : ''}'),
          ),
        for (final w in _bill.warnings)
          Card(
            color: failed
                ? Theme.of(context).colorScheme.errorContainer
                : Colors.amber.withValues(alpha: .15),
            child: ListTile(
              leading: Icon(failed ? Icons.cancel : Icons.warning_amber,
                  color: failed
                      ? Theme.of(context).colorScheme.error
                      : Colors.amber.shade800),
              title: Text(w),
            ),
          ),
        if (dup != null)
          Card(
            color: Colors.orange.withValues(alpha: .15),
            child: ListTile(
              leading: const Icon(Icons.copy_all, color: Colors.orange),
              title: Text(dup.reason),
            ),
          ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _pickedAmountIndex = null),
              decoration: InputDecoration(
                labelText: 'Amount (${widget.state.currency.symbol})',
                border: OutlineInputBorder(
                    borderSide:
                        BorderSide(color: _confColor(_bill.amountConfidence))),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _confChip(_bill.amountConfidence),
        ]),
        if (_bill.amountCandidates.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _bill.appliedAmountLabel.isNotEmpty
                ? 'Amount picked from "${_bill.appliedAmountLabel}" — '
                    'learned from your last bill of this merchant. '
                    'Tap another amount if it is wrong.'
                : 'Amounts read from this bill — tap the correct one. '
                    'KharchaBook will remember its label for this merchant.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          // One horizontal scrolling row (best amount first).
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < _bill.amountCandidates.length; i++) ...[
                ChoiceChip(
                  label: Text(
                      '${widget.state.currency.symbol}${_bill.amountCandidates[i].value.toStringAsFixed(2)}'
                      ' • ${_bill.amountCandidates[i].label}'),
                  selected: _isPicked(i, _bill.amountCandidates[i]),
                  onSelected: (_) => setState(() {
                    _pickedAmountIndex = i;
                    _amount.text =
                        _bill.amountCandidates[i].value.toStringAsFixed(2);
                  }),
                ),
                const SizedBox(width: 8),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _merchant,
              decoration: InputDecoration(
                labelText:
                    _bill.kind == BillKind.upi ? 'Paid to / from' : 'Shop name',
                border: OutlineInputBorder(
                    borderSide: BorderSide(
                        color: _confColor(_bill.merchantConfidence))),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _confChip(_bill.merchantConfidence),
        ]),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.calendar_today,
              color: _confColor(_bill.dateConfidence)),
          title: Text(DateFormat('dd MMM yyyy, hh:mm a').format(_date)),
          subtitle: Text('Date — ${_confLabel(_bill.dateConfidence)}'),
          trailing: const Icon(Icons.edit),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null) {
              setState(() => _date = DateTime(picked.year, picked.month,
                  picked.day, _date.hour, _date.minute));
            }
          },
        ),
        if (_bill.dateCandidates.length > 1) ...[
          const SizedBox(height: 4),
          Text('All dates read — tap the correct one:',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _bill.dateCandidates)
              ChoiceChip(
                label: Text(
                    '${DateFormat('dd MMM yyyy').format(c.date)} • ${c.label}'),
                selected: c.date.year == _date.year &&
                    c.date.month == _date.month &&
                    c.date.day == _date.day,
                onSelected: (_) => setState(() => _date = c.date),
              ),
          ]),
          const SizedBox(height: 12),
        ],
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Expense (paid)')),
            ButtonSegment(value: true, label: Text('Income (received)')),
          ],
          selected: {_isIncome},
          onSelectionChanged: (s) => setState(() {
            _isIncome = s.first;
            if (!_categories.contains(_category)) {
              _category = _isIncome ? 'Other Income' : 'Other';
            }
          }),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _category,
          decoration: InputDecoration(
            labelText:
                'Category${_categoryLearned ? ' (learned from last time)' : ''}',
            border: const OutlineInputBorder(),
          ),
          items: _categories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) => setState(() {
            _category = v!;
            _categoryLearned = false;
          }),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: widget.state.wallets.any((w) => w.name == _wallet)
                  ? _wallet
                  : (widget.state.wallets.isEmpty
                      ? null
                      : widget.state.wallets.first.name),
              decoration: const InputDecoration(
                  labelText: 'Wallet', border: OutlineInputBorder()),
              items: widget.state.wallets
                  .map((w) =>
                      DropdownMenuItem(value: w.name, child: Text(w.name)))
                  .toList(),
              onChanged: (v) => setState(() => _wallet = v!),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _mode,
              decoration: const InputDecoration(
                  labelText: 'Payment mode', border: OutlineInputBorder()),
              items: const ['Cash', 'UPI', 'Card', 'Bank']
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setState(() => _mode = v!),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
              labelText: 'Note (optional)', border: OutlineInputBorder()),
        ),
        if (failed)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Save anyway (payment had failed)'),
            value: _saveAnyway,
            onChanged: (v) => setState(() => _saveAnyway = v ?? false),
          ),
        const SizedBox(height: 8),
      ]),
    );
  }
}
