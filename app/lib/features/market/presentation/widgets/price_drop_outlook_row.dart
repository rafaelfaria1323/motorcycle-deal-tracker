import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/price_drop_outlook.dart';
import '../../domain/repositories/market_behaviour_repository.dart';
import '../price_drop_outlook_text.dart';

/// "Esperar ou comprar já?" (N.83): what the model's other ads did in the
/// 30 days after they were as old as this one. Only for a live listing
/// with a model and a real price; hidden while loading, on an error and
/// below 5 ads followed (`minMarketData`). One row of "Preparar a compra"
/// with the advice (N.216); the figures open in a sheet.
class const PriceDropOutlookRow({required final Listing listing, super.key})
    extends StatefulWidget {
  @override
  State<PriceDropOutlookRow> createState() => _PriceDropOutlookRowState();
}

class _PriceDropOutlookRowState extends State<PriceDropOutlookRow> {
  Future<PriceDropOutlook?>? _future;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    if (listing.isLive &&
        listing.motorcycleId != null &&
        listing.askingPrice != null) {
      _future = _load();
    }
  }

  // An error leaves the snapshot without data: the row stays hidden.
  Future<PriceDropOutlook?> _load() =>
      getIt<MarketBehaviourRepository>().getPriceDropOutlook(widget.listing.id);

  @override
  Widget build(BuildContext context) {
    final future = _future;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<PriceDropOutlook?>(
      future: future,
      builder: (context, snapshot) {
        final outlook = snapshot.data;
        final text = outlook == null
            ? null
            : priceDropOutlookText(outlook, language: context.language);
        if (text == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return ToolRow(
          icon: Icons.hourglass_empty,
          title: context.strings.waitOrBuyNow,
          subtitle: Text(text.advice),
          onTap: () => unawaited(
            showToolSheet(
              context,
              title: context.strings.waitOrBuyNow,
              footnote: context.strings.priceDropOutlookFootnote,
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text.intro),
                  const SizedBox(height: 4),
                  for (final line in text.lines) BulletLine(line),
                  const SizedBox(height: 8),
                  Text(
                    text.advice,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
