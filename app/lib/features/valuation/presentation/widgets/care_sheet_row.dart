import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../listings/domain/entities/bike_care_sheet.dart';
import '../../../listings/presentation/widgets/facts_card.dart';
import '../care_sheet_text.dart';

/// A bike's figures from its owner's manual (N.163) in "A minha mota":
/// one line that opens them in a sheet with the maker's manual to open
/// (N.221; folded in the card before). Nothing when the model has no
/// figures.
class const CareSheetRow({required final BikeCareSheet? sheet, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final facts = careFacts(sheet, language: context.language);
    final manual = manualLink(sheet);
    if (facts.isEmpty && manual == null) return const SizedBox.shrink();
    return ToolRow(
      icon: Icons.menu_book_outlined,
      title: strings.careSheetTitle,
      subtitle: Text(strings.careSheetSummary),
      onTap: () => unawaited(
        showToolSheet(
          context,
          title: strings.careSheetTitle,
          footnote: strings.careSheetNote,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, (label, value)) in facts.indexed) ...[
                if (i > 0) const Divider(height: 1),
                FactRow(label, value),
              ],
              if (manual != null) ...[
                const SizedBox(height: 8),
                ManualButton(manual: manual),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Abrir o manual oficial": the maker's own page, outside the app.
class const ManualButton({required final Uri manual, super.key})
    extends StatelessWidget {
  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.careManualCouldNotOpen;
    if (!await openAd(manual)) showMessage(messenger, failed);
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => unawaited(_open(context)),
    icon: const Icon(Icons.open_in_new),
    label: Text(context.strings.careManual),
  );
}
