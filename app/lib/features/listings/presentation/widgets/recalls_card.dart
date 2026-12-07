import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vehicle_recall.dart';
import '../recall_text.dart';

/// The EU's recalls of a listing's model (N.86, Safety Gate) on its page,
/// as one line in a card (N.215): with [applying], those that can cover
/// this bike's year; else the model's other years (Mercado). Avaliação's
/// are a [RecallsRow] in "Mais a verificar" (N.217).
/// Nothing when there are none; never part of a score.
class const RecallsCard({
  super.key,
  required final List<VehicleRecall> recalls,
  required final bool applying,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final lines = recallLines(
      recalls,
      applying: applying,
      language: context.language,
    );
    if (lines.isEmpty) return const SizedBox.shrink();
    return Card(
      child: RecallsRow(
        lines: lines,
        kind: applying ? .applying : .otherYears,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
    );
  }
}

/// Recalls as one line, their count, that opens them in a sheet (N.215):
/// the ad's page, "A minha mota" and Mercado's models. The icon is in the
/// error colour when they can cover the bike in question.
class const RecallsRow({
  super.key,
  required final List<RecallLine> lines,
  required final RecallsKind kind,
  final EdgeInsetsGeometry contentPadding = EdgeInsets.zero,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final text = recallsText(kind, lines.length, language: context.language);
    final warning = kind == .applying;
    return ListTile(
      contentPadding: contentPadding,
      leading: Icon(
        Icons.report_outlined,
        color: warning ? Theme.of(context).colorScheme.error : null,
      ),
      title: Text(text.row),
      subtitle: switch (text.hint) {
        final hint? => Text(hint),
        null => null,
      },
      trailing: const Icon(Icons.chevron_right),
      onTap: () => unawaited(
        showAppSheet<void>(
          context: context,
          builder: (context) => AppSheet(
            title: Text(text.title),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.note,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                for (final line in lines)
                  _RecallTile(line: line, warning: warning),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One recall in the sheet: its name, what it can do and its facts; a tap
/// opens the Commission's alert.
class const _RecallTile({
  required final RecallLine line,
  required final bool warning,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      Icons.report_outlined,
      color: warning ? Theme.of(context).colorScheme.error : null,
    ),
    title: Text(line.title),
    subtitle: Text([?line.danger, line.facts].join('\n')),
    isThreeLine: line.danger != null,
    trailing: line.link == null ? null : const Icon(Icons.open_in_new),
    onTap: switch (line.link) {
      final link? => () => openAd(link),
      null => null,
    },
  );
}
