import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../valuation/domain/entities/fuel_price.dart';
import '../../../valuation/domain/repositories/fuel_price_repository.dart';
import '../../domain/entities/listing.dart';
import '../trip_text.dart';

/// "Vale a viagem?" (N.212): for a bike far from home, the verdict in the
/// colour of its news, the saving against the trip in one sentence, then
/// the round trip, the ride home and, on a risky ad, what to ask first.
/// Hidden near home, without a home or before DGEG's price loads. One row
/// of "Preparar a compra" with the verdict (N.216); the rest in a sheet.
class const TripRow({required final Listing listing, super.key})
    extends StatefulWidget {
  @override
  State<TripRow> createState() => _TripRowState();
}

/// The round trip, the ride home, the call before going.
const _icons = [
  Icons.directions_car_outlined,
  Icons.two_wheeler,
  Icons.phone_outlined,
];

class _TripRowState extends State<TripRow> {
  late final Future<FuelPrice?> _fuel = _load();

  /// No price, no row: a failed read, or none stored yet.
  Future<FuelPrice?> _load() async {
    if (widget.listing.distanceKm == null) return null;
    try {
      return await getIt<FuelPriceRepository>().latest();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<FuelPrice?>(
    future: _fuel,
    builder: (context, snapshot) {
      final trip = tripEstimate(widget.listing, fuelPrice: snapshot.data);
      if (trip == null) return const SizedBox.shrink();
      final language = context.language;
      final theme = Theme.of(context);
      final colors = AppColors.of(context);
      final saving = tripSavingLine(trip, language: language);
      final headline = tripHeadline(trip, language: language);
      final verdictColour = switch (trip.verdict) {
        .worth => colors.positive,
        .notWorth => colors.negative,
        _ => theme.colorScheme.primary,
      };
      return ToolRow(
        icon: Icons.directions_car_outlined,
        title: context.strings.tripTitle,
        subtitle: Text(headline, style: TextStyle(color: verdictColour)),
        onTap: () => unawaited(
          showToolSheet(
            context,
            title: context.strings.tripTitle,
            footnote: tripFootnote(trip, language: language),
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: verdictColour,
                  ),
                ),
                if (saving != null) ...[
                  const SizedBox(height: 2),
                  Text(saving),
                ],
                const SizedBox(height: 8),
                for (final (i, line) in tripLines(
                  trip,
                  language: language,
                ).indexed)
                  BulletLine(line, icon: _icons[i]),
              ],
            ),
          ),
        ),
      );
    },
  );
}
