import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_version.dart';
import '../../data/update_service.dart';
import 'app_toast.dart';

/// Check GitHub for a newer KharchaBook and, if found, show the
/// animated "Update available" dialog with Download / Later.
///
/// Silent on app start ([manual] false): no internet or no update
/// means nothing is shown. From Settings ([manual] true) the user
/// always gets an answer toast.
Future<void> checkAndShowUpdate(
  BuildContext context, {
  bool manual = false,
}) async {
  final info = await UpdateService.checkForUpdate();
  if (!context.mounted) return;
  if (info == null) {
    if (manual) {
      AppToast.info(
        context,
        'You are on the latest version (v$kAppVersion), '
        'or the update check could not reach the internet.',
      );
    }
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Update available',
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (dialogContext, _, __) => AlertDialog(
      icon: Icon(
        Icons.system_update,
        size: 40,
        color: Theme.of(dialogContext).colorScheme.primary,
      ),
      title: Text('Update available v${info.version}'),
      content: Text(
        'A new KharchaBook version is ready. Download it and install '
        'it over this app — your data stays safe.\n\n'
        'Current version: v$kAppVersion',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Later'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.download),
          label: const Text('Download'),
          onPressed: () async {
            Navigator.pop(dialogContext);
            final uri = Uri.parse(info.downloadUrl);
            final ok = await launchUrl(uri,
                mode: LaunchMode.externalApplication);
            if (!ok && context.mounted) {
              AppToast.error(
                  context, 'Could not open the download link.');
            }
          },
        ),
      ],
    ),
    transitionBuilder: (dialogContext, animation, _, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: curved, child: child),
      );
    },
  );
}
