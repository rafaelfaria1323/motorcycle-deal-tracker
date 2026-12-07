import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../valuation/presentation/widgets/import_cost_card.dart';
import '../../domain/entities/listing.dart';
import '../recall_text.dart';
import 'recalls_row.dart';

/// "Mais a explorar" at the end of Mercado (N.218): questions beyond this
/// ad, one line each, opening a sheet: the EU recalls of the model's other
/// years (N.215) and what the same bike would cost bought abroad (F.4).
/// Each line only when it has something to say; the card only when one
/// has. None of it is part of a score.
class const MoreToExploreCard({required final Listing listing, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final recalls = recallLines(
      listing.recalls,
      applying: false,
      language: context.language,
    );
    final rows = [
      if (recalls.isNotEmpty)
        RecallsRow(lines: recalls, kind: RecallsKind.otherYears),
      if (listing.askingPrice case final asking?)
        ImportCostRow(
          key: ValueKey(listing.id),
          estimate: asking,
          year: listing.year,
          mileage: listing.mileage,
          engineCc: listing.engineCc,
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: context.strings.moreToExploreTitle,
      children: rows,
    );
  }
}
