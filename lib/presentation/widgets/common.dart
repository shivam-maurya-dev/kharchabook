import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/category.dart';
import '../../domain/transaction.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.subtitle = '',
  });
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 72, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
          ]),
        ),
      );
}

class TxnTile extends StatelessWidget {
  final Txn txn;
  final String Function(double) money;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  const TxnTile({
    super.key,
    required this.txn,
    required this.money,
    this.onTap,
    this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final info = categoryInfo(txn.category);
    final isIncome = txn.type == TxnType.income;
    final isTransfer = txn.type == TxnType.transfer;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: info.color.withValues(alpha: .15),
        child: Icon(isTransfer ? Icons.swap_horiz : info.icon, color: info.color),
      ),
      title: Text(isTransfer ? '${txn.wallet} → ${txn.toWallet}' : txn.category),
      subtitle: Text(
          '${DateFormat('dd MMM yyyy').format(txn.date)} • ${txn.wallet} • ${txn.paymentMode}'
          '${txn.isRecurring ? ' • ${txn.recurrence}' : ''}'
          '${txn.note.isEmpty ? '' : ' • ${txn.note}'}'
          '${txn.attachmentPath.isEmpty ? '' : ' • 📎 bill photo'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          '${isIncome ? '+' : isTransfer ? '' : '-'}${money(txn.amount)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isIncome
                ? Colors.green
                : isTransfer
                    ? Theme.of(context).colorScheme.outline
                    : Colors.red,
          ),
        ),
        if (onDelete != null)
          IconButton(
              icon: const Icon(Icons.delete_outline), onPressed: onDelete),
      ]),
      onTap: onTap,
    );
  }
}

Future<bool> confirmDialog(BuildContext context, String title, String body) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
      ],
    ),
  );
  return result ?? false;
}

/// Shows a SnackBar with an Undo action after a delete.
void showUndoSnackBar(
    BuildContext context, String message, Future<void> Function() onUndo) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 5),
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () async {
        try {
          await onUndo();
        } catch (_) {}
      },
    ),
  ));
}

void showErrorSnackBar(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Something went wrong: $error')));
}
