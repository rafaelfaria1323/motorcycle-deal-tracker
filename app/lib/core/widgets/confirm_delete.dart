import 'package:material_ui/material_ui.dart';

import '../localization/localizations.dart';
import 'app_sheet.dart';

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,

  /// The red button's label; "Eliminar" unless the action is another one
  /// that can't be undone, such as leaving a shared list (N.191).
  String? confirmLabel,
}) async {
  final confirmed = await showAppSheet<bool>(
    context: context,
    builder: (context) => AppSheet(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.strings.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel ?? context.strings.delete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
