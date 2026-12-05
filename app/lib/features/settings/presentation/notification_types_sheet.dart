import 'package:material_ui/material_ui.dart';

import '../../../core/localization/localizations.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/notification_kind.dart';
import 'push_text.dart';

/// "Tipos de notificação" (N.207): a switch per kind of notification, for
/// all the account's devices, grouped as alerts, summaries and reminders,
/// and (for admins) administration. Gives the kinds turned off, or null
/// when cancelled.
Future<Set<NotificationKind>?> showNotificationTypesSheet(
  BuildContext context, {
  required Set<NotificationKind> muted,
  required bool admin,
}) => showAppSheet<Set<NotificationKind>>(
  context: context,
  builder: (_) => _NotificationTypesSheet(muted: muted, admin: admin),
);

class const _NotificationTypesSheet({
  required final Set<NotificationKind> muted,
  required final bool admin,
}) extends StatefulWidget {
  @override
  State<_NotificationTypesSheet> createState() =>
      _NotificationTypesSheetState();
}

class _NotificationTypesSheetState extends State<_NotificationTypesSheet> {
  late final Set<NotificationKind> _muted = {...widget.muted};

  Widget _group(String title, List<NotificationKind> kinds) {
    final theme = Theme.of(context);
    final language = context.language;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        for (final kind in kinds)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(notificationKindName(kind, language: language)),
            subtitle: switch (notificationKindHint(kind, language: language)) {
              final hint? => Text(hint),
              null => null,
            },
            value: !_muted.contains(kind),
            onChanged: (on) =>
                setState(() => on ? _muted.remove(kind) : _muted.add(kind)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return AppSheet(
      title: Text(strings.notificationTypes),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.notificationTypesIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            _group(strings.notificationTypesAlerts, NotificationKind.alerts),
            _group(strings.notificationTypesOthers, NotificationKind.others),
            if (widget.admin)
              _group(strings.administration, NotificationKind.admin),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop({..._muted}),
          child: Text(strings.save),
        ),
      ],
    );
  }
}
