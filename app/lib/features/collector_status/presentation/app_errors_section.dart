import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/injection.dart';
import '../../../core/localization/localizations.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/show_message.dart';
import '../data/app_errors_repository.dart';
import '../domain/app_error.dart';
import 'app_error_text.dart';

/// "Erros da app" (admins, N.234): the app's uncaught errors of the last
/// 30 days, one row per kind, latest first. The message leads; under it
/// how often and when last, then the device, build and page. The icon
/// takes the error colour when the kind was seen in the last 24 hours. A
/// tap opens the whole error, stack included, to read and copy.
class const AppErrorsSection({super.key}) extends StatefulWidget {
  @override
  State<AppErrorsSection> createState() => _AppErrorsSectionState();
}

class _AppErrorsSectionState extends State<AppErrorsSection> {
  late final Future<List<AppError>?> _errors = getIt<AppErrorsRepository>()
      .get()
      .then<List<AppError>?>((e) => e, onError: (Object _) => null);

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: context.strings.appErrorsTitle,
      footnote: context.strings.appErrorsNote,
      children: [
        FutureBuilder(
          future: _errors,
          builder: (context, snapshot) {
            if (snapshot.connectionState != .done) {
              return BulletLine(context.strings.appErrorsReading);
            }
            final errors = snapshot.data;
            if (errors == null) {
              return BulletLine(context.strings.appErrorsFailed);
            }
            if (errors.isEmpty) {
              return BulletLine(
                context.strings.appErrorsNone,
                icon: Icons.check_circle_outline,
              );
            }
            return Column(
              children: [
                for (final error in errors)
                  _ErrorTile(
                    error: error,
                    onTap: () => unawaited(_open(error)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _open(AppError error) async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final details = appErrorDetails(error, language: context.language);
    final copy = await showAppSheet<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AppSheet(
          title: Text(strings.appErrorSheetTitle),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(error.message, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SelectableText(
                appErrorLines(error, language: context.language).join('\n'),
                style: theme.textTheme.bodyMedium,
              ),
              if (error.stack case final stack?) ...[
                const SizedBox(height: 12),
                SelectableText(stack, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.close),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.copy),
              label: Text(strings.appErrorCopy),
            ),
          ],
        );
      },
    );
    if (copy != true) return;
    try {
      await Clipboard.setData(ClipboardData(text: details));
      showMessage(messenger, strings.appErrorCopied);
    } on Object {
      showMessage(messenger, strings.couldNotCopySelectTextInstead);
    }
  }
}

class const _ErrorTile({
  required final AppError error,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        Icons.bug_report_outlined,
        color: isRecentAppError(error) ? scheme.error : scheme.onSurfaceVariant,
      ),
      title: Text(error.message, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        appErrorLines(error, language: context.language).join('\n'),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
