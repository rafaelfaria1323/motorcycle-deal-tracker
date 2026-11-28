import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/entities/listing.dart';
import 'score_breakdown.dart';
import 'score_explanation.dart';

export 'score_breakdown.dart';

/// The slices in the database's order, with the weights
/// combine_deal_score() uses when a breakdown doesn't carry its own.
const _slices = {'price': 35, 'year_mileage': 20, 'risk': 10, 'seller': 10};

/// The Deal Score's whole calculation from the stored breakdown
/// (combine_deal_score() and recalculate_deal_scores()), or null for an
/// unscored listing. The slices' points add up to the weighted average;
/// the equipment bonus and any cap then give the score.
ScoreBreakdown? scoreBreakdownOf(
  Listing listing, {
  AppLanguage language = .portuguese,
}) {
  final score = listing.dealScore;
  final data = listing.scoreBreakdown;
  if (score == null || data == null) return null;
  final scores = (data['scores'] as Map?) ?? const {};
  if (scores.isEmpty) return null;
  final weights = (data['weights'] as Map?) ?? const {};
  final messages = language.messages;

  double? scoreOf(String slice) => (scores[slice] as num?)?.toDouble();
  double weightOf(String slice) =>
      ((weights[slice] as num?) ?? _slices[slice]!).toDouble();
  final usedWeight = [
    for (final slice in _slices.keys)
      if (scoreOf(slice) != null) weightOf(slice),
  ].fold<double>(0, (sum, weight) => sum + weight);

  String number(num value) => Formatters.decimal(
    value,
    decimals: value == value.roundToDouble() ? 0 : 1,
    language: language,
  );
  String outOf100(num value) => messages.scoreOutOf100(score: number(value));
  String percent(num value) => Formatters.percent(value, language: language);

  final rows = <ScoreBreakdownRow>[];
  var weighted = 0.0;
  for (final slice in _slices.keys) {
    final label = switch (slice) {
      'price' => messages.scoreSlicePrice,
      'year_mileage' => messages.scoreSliceYearMileage,
      'risk' => messages.scoreSliceRisk,
      _ => messages.scoreSliceSeller,
    };
    final sliceScore = scoreOf(slice);
    if (sliceScore == null) {
      rows.add(
        ScoreBreakdownRow(
          label: label,
          details: [_notCounted(slice, listing, data, language)],
        ),
      );
      continue;
    }
    final share = weightOf(slice) / usedWeight;
    final points = sliceScore * share;
    weighted += points;
    rows.add(
      ScoreBreakdownRow(
        label: label,
        score: outOf100(sliceScore),
        share: messages.scoreWeight(share: percent(share * 100)),
        points: messages.scorePoints(
          points: Formatters.decimal(points, language: language),
        ),
        details: switch (slice) {
          'price' => _priceDetails(listing, data, language),
          'year_mileage' => _yearMileageDetails(
            listing,
            data,
            language,
            outOf100,
          ),
          'risk' => [
            messages.scoreRiskRule(
              risk: '${listing.riskScore ?? (100 - sliceScore).round()}',
            ),
          ],
          _ => [
            if ((data['dealer_bikes'] as num?)?.toInt() case final bikes?)
              messages.scoreSellerFrom(bikes: '$bikes'),
          ],
        },
      ),
    );
  }

  final bonus = (data['equipment_bonus'] as num?)?.toInt() ?? 0;
  final totals = [
    ScoreBreakdownTotal(
      messages.scoreWeightedAverage,
      Formatters.decimal(weighted, language: language),
    ),
    if (bonus > 0)
      ScoreBreakdownTotal(switch (extrasText(
        data,
        key: 'valued_extras',
        language: language,
      )) {
        final extras? => messages.scoreEquipmentBonusFor(extras: extras),
        null => messages.scoreEquipmentBonus,
      }, '+$bonus'),
    if (data['capped_without_price'] == true)
      ScoreBreakdownTotal(messages.scoreCapWithoutPrice, '70'),
    if (data['capped_for_damage'] == true)
      ScoreBreakdownTotal(messages.scoreCapDamage, '79'),
    if (data['capped_for_legalisation'] == true)
      ScoreBreakdownTotal(messages.scoreCapLegalisation, '79'),
    ScoreBreakdownTotal('Deal Score', '$score', isResult: true),
  ];
  return ScoreBreakdown(rows: rows, totals: totals);
}

/// Why a slice without data doesn't count.
String _notCounted(
  String slice,
  Listing listing,
  Map<String, dynamic> data,
  AppLanguage language,
) {
  final messages = language.messages;
  switch (slice) {
    case 'price':
      final comparables = (data['market_listing_count'] as num?)?.toInt();
      return listing.askingPrice == null
          ? messages.scoreNotCountedNoPrice
          : messages.scoreNotCountedFewComparables(
              count: '${comparables ?? 0}',
            );
    case 'year_mileage':
      return messages.scoreNotCountedNoYearMileage;
    case 'risk':
      return messages.scoreNotCountedNoRisk;
  }
  return listing.sellerType == SellerType.dealer
      ? messages.scoreNotCountedSmallDealer
      : messages.scoreNotCountedPrivate;
}

/// The price against the value it was judged by (the estimate, less a
/// repair allowance or the legalisation when they apply, or a new one's
/// price for a nearly new bike), then the rule that turns it into points.
List<String> _priceDetails(
  Listing listing,
  Map<String, dynamic> data,
  AppLanguage language,
) {
  final messages = language.messages;
  num? value(String key) => data[key] as num?;
  final (reference, referenceValue, pct) = data['price_from_new'] == true
      ? (messages.scoreReferenceNew, value('new_price'), value('pct_below_new'))
      : value('legalised_value') != null
      ? (
          messages.scoreReferenceLegalised,
          value('legalised_value'),
          value('pct_below_legalised_value'),
        )
      : value('damaged_value') != null
      ? (
          messages.scoreReferenceDamaged,
          value('damaged_value'),
          value('pct_below_damaged_value'),
        )
      : (
          messages.scoreReferenceEstimate,
          value('market_price'),
          value('pct_below_market'),
        );
  return [
    if (referenceValue != null && pct != null)
      if (pct.abs() < 0.05)
        messages.scorePriceAt(
          reference: reference,
          price: Formatters.price(
            referenceValue.toDouble(),
            language: language,
          ),
        )
      else
        (pct > 0 ? messages.scorePriceBelow : messages.scorePriceAbove)(
          pct: Formatters.percent(pct.abs(), decimals: 1, language: language),
          reference: reference,
          price: Formatters.price(
            referenceValue.toDouble(),
            language: language,
          ),
        ),
    if (data['price_from_new'] != true) ..._blendDetails(data, language),
    ..._versionDetails(data, language),
    messages.scorePriceRule,
  ];
}

/// How the estimate was made once likely sales counted (N.139): the median
/// of the ads for sale and the last asking price of the bikes that left and
/// were likely sold, each with its share.
List<String> _blendDetails(Map<String, dynamic> data, AppLanguage language) {
  final weight = (data['sold_weight'] as num?)?.toDouble();
  final asking = data['asking_median'] as num?;
  final soldPrice = data['sold_price'] as num?;
  final sold = (data['sold_count'] as num?)?.toInt();
  if (weight == null ||
      weight <= 0 ||
      asking == null ||
      soldPrice == null ||
      sold == null) {
    return const [];
  }
  String share(double value) =>
      Formatters.percent(value * 100, language: language);
  return [
    language.messages.scoreEstimateBlend(
      askingShare: share(1 - weight),
      ads: '${(data['market_listing_count'] as num?)?.toInt() ?? 0}',
      asking: Formatters.price(asking.toDouble(), language: language),
      soldShare: share(weight),
      sold: '$sold',
      soldPrice: Formatters.price(soldPrice.toDouble(), language: language),
    ),
  ];
}

/// The versions that moved the estimate (N.136): each one's price
/// difference learnt from the model's ads, with how many taught it.
List<String> _versionDetails(Map<String, dynamic> data, AppLanguage language) {
  final messages = language.messages;
  return [
    for (final note in (data['version_premiums'] as List? ?? const []))
      if (note case {
        'version': final String code,
        'pct': final num pct,
        'ads': final num ads,
      })
        if (versionLabels[code] case final version?)
          (pct >= 0 ? messages.scoreVersionAbove : messages.scoreVersionBelow)(
            version: version,
            pct: Formatters.percent(pct.abs(), decimals: 1, language: language),
            ads: '${ads.toInt()}',
          ),
  ];
}

/// The versions whose price the database learns (model_version_premiums):
/// names as the sites write them, never translated.
const versionLabels = {'e_clutch': eClutchLabel, 'a2_limited': 'A2 (35 kW)'};

/// The two parts of the year/mileage slice and their shares, once the
/// breakdown carries them (scored since N.126).
List<String> _yearMileageDetails(
  Listing listing,
  Map<String, dynamic> data,
  AppLanguage language,
  String Function(num) outOf100,
) {
  final messages = language.messages;
  final mileageScore = data['mileage_score'] as num?;
  final yearScore = data['year_score'] as num?;
  final mileageShare = (data['mileage_share'] as num?)?.toDouble();
  String share(double? value) => value == null
      ? ''
      : messages.scorePartShare(
          share: Formatters.percent(value * 100, language: language),
        );
  return [
    if (mileageScore != null)
      listing.mileage == null
          ? messages.scorePartMileageHidden(
              score: outOf100(mileageScore),
              share: share(mileageShare),
            )
          : messages.scorePartMileage(
              mileage: Formatters.mileage(listing.mileage, language: language),
              score: outOf100(mileageScore),
              share: share(mileageShare),
            ),
    if (yearScore != null)
      messages.scorePartYear(
        year: '${listing.year ?? ''}',
        score: outOf100(yearScore),
        share: share(mileageShare == null ? null : 1 - mileageShare),
      ),
    if (mileageScore != null) messages.scoreMileageRule,
    if (yearScore != null) messages.scoreYearRule,
  ];
}
