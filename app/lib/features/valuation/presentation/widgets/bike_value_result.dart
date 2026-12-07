import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/new_price_text.dart';
import '../../../listings/presentation/widgets/listing_header.dart'
    show ListingScoreTiles;
import '../../../listings/presentation/widgets/new_price_card.dart';
import '../../../listings/presentation/widgets/offer_card.dart';
import '../../../listings/presentation/widgets/score_breakdown_card.dart';
import '../../../listings/presentation/widgets/score_explanation_card.dart';
import '../../../listings/presentation/widgets/seller_message_row.dart';
import '../../../market/domain/repositories/market_behaviour_repository.dart';
import '../../domain/entities/bike_condition.dart';
import '../../domain/entities/bike_value.dart';
import '../../domain/entities/bike_value_request.dart';
import '../bike_value_queries.dart';
import '../bike_value_text.dart';
import '../comparable_years.dart';
import '../typed_ad.dart';
import 'bike_value_card.dart';
import 'import_cost_card.dart';

/// What "Calcular" or "Avaliar" gave, under the valuation form: the value
/// ([BikeValueCard], after the import calculator when [importing]), that
/// the request waits, or, for an ad typed by hand (N.105), its scores, the
/// offer and the message to the seller as on a stored ad. [condition] is
/// what the owner or the ad says of the bike; [onRetry] asks again.
class const BikeValueResult({
  required final Future<BikeValueOutcome?> outcome,
  required final BikeCondition condition,
  required final bool importing,
  required final VoidCallback onRetry,
  super.key,
}) extends StatefulWidget {
  @override
  State<BikeValueResult> createState() => _BikeValueResultState();
}

class _BikeValueResultState extends State<BikeValueResult> {
  final _repository = getIt<MarketBehaviourRepository>();

  /// The typed ad's listing, kept while the outcome and condition stay, so
  /// its cards keep what they loaded.
  (BikeValueOutcome, BikeCondition, Listing)? _typedListing;

  /// The typed ad's Deal Score and Risk Score (N.107), asked again only
  /// when the outcome or the condition changes.
  (BikeValueOutcome, BikeCondition, Future<TypedAdScore?>)? _typedScore;

  BikeCondition get _condition => widget.condition;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BikeValueOutcome?>(
      future: widget.outcome,
      builder: (context, snapshot) {
        final strings = context.strings;
        if (snapshot.error is BikeValueRequestLimit) {
          return StateMessage(
            icon: Icons.hourglass_top,
            title: strings.bikeValueRequestLimit,
          );
        }
        if (snapshot.error is AdCheckDailyLimit) {
          return StateMessage(
            icon: Icons.hourglass_top,
            title: strings.adCheckDailyLimit,
          );
        }
        if (snapshot.hasError) {
          return StateMessage(
            icon: Icons.cloud_off_outlined,
            title: strings.bikeValueCouldNotCalculate,
            actionLabel: strings.retry,
            onAction: widget.onRetry,
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        // The ad opened: nothing to show under the form.
        final outcome = snapshot.data;
        if (outcome == null) return const SizedBox.shrink();
        if (outcome.signIn) {
          return StateMessage(icon: Icons.login, title: strings.checkAdSignIn);
        }
        if (outcome.ad && outcome.value == null) {
          return StateMessage(
            icon: Icons.hourglass_top,
            title: strings.checkAdWaitingTitle,
            message: strings.checkAdWaitingBody,
          );
        }
        final value = outcome.value;
        if (outcome.typed case final typed? when value != null) {
          return _typedResult(outcome, typed, value);
        }
        final card = _valueCard(context, outcome, value);
        if (value == null || !widget.importing) return card;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ImportCostCard(
              estimate: conditionEstimate(value, _condition),
              year: outcome.year,
              mileage: outcome.mileage,
            ),
            const SizedBox(height: 16),
            card,
          ],
        );
      },
    );
  }

  /// The typed ad (N.105): its Deal Score and Risk Score and why (N.107),
  /// what to offer and the message to the seller, as on a stored ad, then
  /// the value it comes from.
  Widget _typedResult(
    BikeValueOutcome outcome,
    TypedAdFacts typed,
    BikeValue value,
  ) {
    final asked = _typedScore;
    final Future<TypedAdScore?> score;
    if (asked != null && asked.$1 == outcome && asked.$2 == _condition) {
      score = asked.$3;
    } else {
      // Without its score the ad still gets the offer, from the value.
      score = _repository
          .scoreTypedAd(
            typed.motorcycleId,
            year: outcome.year,
            mileage: outcome.mileage,
            price: typed.price,
            privateSeller: typed.seller == SellerType.private,
            condition: _condition,
            title: typed.title,
            description: typed.description,
            fromYear: outcome.years.from,
            toYear: outcome.years.to,
          )
          .then<TypedAdScore?>((s) => s, onError: (Object _) => null);
      _typedScore = (outcome, _condition, score);
    }
    return FutureBuilder<TypedAdScore?>(
      future: score,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final listing = _typedAdListing(outcome, typed, value, snapshot.data);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (outcome.waiting) ...[
              Text(
                context.strings.checkAdTypedWaiting,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
            ],
            if (listing.dealScore != null) ...[
              ListingScoreTiles(listing: listing),
              const SizedBox(height: 16),
              ScoreExplanationCard(listing: listing),
              const SizedBox(height: 16),
              ScoreBreakdownCard(listing: listing),
              const SizedBox(height: 16),
            ],
            OfferCard(key: ObjectKey(listing), listing: listing),
            const SizedBox(height: 16),
            // One line that opens the message (N.216).
            if (!listing.isRemoved) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SellerMessageRow(
                    key: ObjectKey(listing),
                    listing: listing,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (newPriceLines(
              listing,
              language: context.language,
            ).isNotEmpty) ...[
              NewPriceCard(listing: listing),
              const SizedBox(height: 16),
            ],
            _valueCard(context, outcome, value),
          ],
        );
      },
    );
  }

  /// The value's card, under "Comparado só com anúncios de …" when years
  /// were chosen.
  Widget _valueCard(
    BuildContext context,
    BikeValueOutcome outcome,
    BikeValue? value,
  ) {
    final card = BikeValueCard(
      name: outcome.name,
      year: outcome.year,
      value: value,
      market: outcome.market,
      condition: _condition,
      exit: outcome.exit,
    );
    final line = comparableYearsText(outcome.years, language: context.language);
    if (line == null) return card;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          line,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        card,
      ],
    );
  }

  /// The typed ad as a listing, kept while the outcome, the condition and
  /// the score stay, so its cards keep what they loaded.
  Listing _typedAdListing(
    BikeValueOutcome outcome,
    TypedAdFacts typed,
    BikeValue value,
    TypedAdScore? score,
  ) {
    final kept = _typedListing;
    if (kept != null &&
        kept.$1 == outcome &&
        kept.$2 == _condition &&
        kept.$3.dealScore == score?.dealScore &&
        kept.$3.riskScore == score?.riskScore) {
      return kept.$3;
    }
    final listing = typedAdListing(
      motorcycleId: typed.motorcycleId,
      name: outcome.name,
      year: outcome.year,
      mileage: outcome.mileage,
      price: typed.price,
      sellerType: typed.seller,
      value: value,
      condition: _condition,
      catalog: outcome.catalog,
      score: score,
      description: typed.description,
      daysListed: typed.daysListed,
      initialPrice: typed.initialPrice,
    );
    _typedListing = (outcome, _condition, listing);
    return listing;
  }
}
