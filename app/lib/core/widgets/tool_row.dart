import 'package:material_ui/material_ui.dart';

import 'app_sheet.dart';

/// One tool of a group as a single line (N.216): its icon, name and the
/// gist, a chevron, and a tap that opens it (usually [showToolSheet]).
/// Laid out to sit in a card, without its own padding.
class const ToolRow({
  required final IconData icon,
  required final String title,
  required final VoidCallback onTap,
  final Widget? subtitle,

  /// The icon's colour when the line warns (N.217); the theme's otherwise.
  final Color? iconColor,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: iconColor),
    title: Text(title),
    subtitle: subtitle,
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

/// A [ToolRow]'s whole content in a sheet (N.216): [title], what
/// [builder] lays out, and the muted [footnote] under it, as the cards
/// had them. [builder] runs in the sheet, so its state lives there.
Future<void> showToolSheet(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  String? footnote,
}) => showAppSheet<void>(
  context: context,
  builder: (context) {
    final theme = Theme.of(context);
    return AppSheet(
      title: Text(title),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          builder(context),
          if (footnote != null) ...[
            const SizedBox(height: 12),
            Text(
              footnote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  },
);
