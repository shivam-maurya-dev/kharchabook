import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/category.dart';
import '../../core/ui_style.dart';
import '../../domain/transaction.dart';
import 'app_toast.dart';

export 'app_toast.dart';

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
          '${DateFormat('dd MMM yyyy').format(txn.date)} • ${txn.wallet}'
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

/// 3D attractive confirmation: the card flips/scales in with depth,
/// a glowing icon medallion, and Cancel / confirm buttons. Delete
/// confirmations (title contains "Delete") get the red treatment.
Future<bool> confirmDialog(BuildContext context, String title, String body,
    {String? confirmLabel, IconData? icon, bool? destructive}) async {
  final isDelete = destructive ?? title.toLowerCase().contains('delete');
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: .45),
    transitionDuration: const Duration(milliseconds: 380),
    transitionBuilder: (c, anim, _, child) {
      final t = Curves.easeOutBack.transform(anim.value.clamp(0, 1));
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0016)
          ..rotateX((1 - t) * -0.9)
          ..scaleByDouble(0.7 + 0.3 * t, 0.7 + 0.3 * t, 1, 1),
        child: Opacity(opacity: anim.value.clamp(0, 1), child: child),
      );
    },
    pageBuilder: (c, _, __) {
      final scheme = Theme.of(c).colorScheme;
      final accent = isDelete ? scheme.error : scheme.primary;
      final accentBox =
          isDelete ? scheme.errorContainer : scheme.primaryContainer;
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              decoration: UiStyleTheme.of(c).isOriginal
                  ? BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: .25),
                            blurRadius: 30,
                            offset: const Offset(0, 12))
                      ],
                    )
                  : UiStyleTheme.of(c).decoration(scheme,
                      color: scheme.surface,
                      radius: UiStyleTheme.of(c).cardRadius + 4,
                      strong: true),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accentBox, accent.withValues(alpha: .55)],
                      ),
                      boxShadow: [
                        BoxShadow(
                            color: accent.withValues(alpha: .45),
                            blurRadius: 22,
                            offset: const Offset(0, 10)),
                      ],
                    ),
                    child: Icon(
                        icon ??
                            (isDelete
                                ? Icons.delete_forever_outlined
                                : Icons.help_outline),
                        size: 38,
                        color: isDelete
                            ? scheme.onErrorContainer
                            : scheme.onPrimaryContainer),
                  ),
                  const SizedBox(height: 18),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: Theme.of(c)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(body,
                      textAlign: TextAlign.center,
                      style: Theme.of(c).textTheme.bodyMedium),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: isDelete
                            ? FilledButton.styleFrom(
                                backgroundColor: scheme.error,
                                foregroundColor: scheme.onError)
                            : null,
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(confirmLabel ??
                            (isDelete ? 'Delete' : 'Yes')),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Shows a top-right toast with an Undo action after a delete.
void showUndoToast(
    BuildContext context, String message, Future<void> Function() onUndo) {
  AppToast.success(
    context,
    message,
    actionLabel: 'Undo',
    duration: const Duration(seconds: 5),
    onAction: () async {
      try {
        await onUndo();
      } catch (_) {}
    },
  );
}

void showErrorToast(BuildContext context, Object error) {
  AppToast.error(context, 'Something went wrong: $error');
}
