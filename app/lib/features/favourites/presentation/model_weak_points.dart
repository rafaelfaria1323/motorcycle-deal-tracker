import '../../../core/localization/localizations.dart';
import '../../listings/domain/entities/listing.dart';
import 'viewing_checklist.dart';

/// A fault the model is known for (N.214). Only points a reputable source
/// backs are here, each one named in `docs/sources.md`: MCN's used guides,
/// long-term tests and owner reviews (a fault several owners report), a
/// recall, or the owners' club. A model without such a point gets none.
/// [code] is stored as `weak:<code>` (never change it).
enum ModelWeakPoint {
  frameCorrosion('frame_corrosion'),
  steeringBearings('steering_bearings'),
  starterSwitch('starter_switch'),
  coolantPipes('coolant_pipes'),
  r1Gearbox('r1_gearbox'),
  rearLinkage('rear_linkage'),
  coolantReservoir('coolant_reservoir'),
  indicatorRelay('indicator_relay'),
  exhaustCorrosion('exhaust_corrosion'),
  sideStand('side_stand'),
  charging('charging'),
  rearHub('rear_hub');

  const ModelWeakPoint(this.code);

  final String code;

  String get key => 'weak:$code';
}

/// The models with weak points, by brand and the model's name lower-cased
/// without spaces, hyphens or underscores (as [isSportBike]).
enum _WeakModel {
  // Before the MT-07: "MT-07 Tracer" is a Tracer.
  tracer700(r'tracer7|mt07tracer'),
  mt07(r'^mt07'),
  r7(r'^(yzf)?r7(abs)?$'),
  r1(r'^(yzf)?r1m?(abs)?$'),
  r3(r'^(yzf)?r3(abs)?$'),
  cb650r(r'^cb650r'),
  cbr650r(r'^cbr650r'),
  cb125r(r'^cb125r'),
  cbr600rr(r'^cbr600rr');

  const _WeakModel(this.pattern);

  final String pattern;
}

const _brandModels = {
  'yamaha': [
    _WeakModel.tracer700,
    _WeakModel.mt07,
    _WeakModel.r7,
    _WeakModel.r1,
    _WeakModel.r3,
  ],
  'honda': [
    _WeakModel.cb650r,
    _WeakModel.cbr650r,
    _WeakModel.cb125r,
    _WeakModel.cbr600rr,
  ],
};

/// A point and the model years it covers (both ends included; null for
/// no end).
typedef _Point = ({ModelWeakPoint point, int? from, int? to});

const _points = <_WeakModel, List<_Point>>{
  .mt07: [
    // MCN owner reviews (2014-2018 and 2021-2024): thin paint, rust.
    (point: .frameCorrosion, from: null, to: null),
    // The MT-07 owners' club (Ride magazine's used guide).
    (point: .steeringBearings, from: null, to: null),
    // MCN owner reviews of the 2014-2017 bike.
    (point: .starterSwitch, from: null, to: 2017),
  ],
  .tracer700: [
    // MCN owner reviews of the 2016-2019 bike.
    (point: .frameCorrosion, from: null, to: null),
    (point: .starterSwitch, from: null, to: 2019),
    (point: .coolantPipes, from: null, to: 2019),
  ],
  // The R7 of 2021 on, not the 1999 homologation special.
  .r7: [(point: .frameCorrosion, from: 2021, to: null)],
  .r1: [
    // The 2015 recall (second gear) and MCN's used guide.
    (point: .r1Gearbox, from: 2015, to: 2015),
    // MCN's used guide.
    (point: .rearLinkage, from: null, to: null),
  ],
  // MCN's used guide: early bikes.
  .r3: [(point: .coolantReservoir, from: null, to: 2018)],
  // MCN owner reviews.
  .cb650r: [
    (point: .indicatorRelay, from: null, to: null),
    (point: .exhaustCorrosion, from: null, to: null),
  ],
  .cb125r: [(point: .exhaustCorrosion, from: null, to: null)],
  // MCN long-term test.
  .cbr650r: [(point: .sideStand, from: null, to: null)],
  // MCN's used guide.
  .cbr600rr: [
    (point: .charging, from: null, to: null),
    (point: .rearHub, from: null, to: null),
  ],
};

final _patterns = <_WeakModel, RegExp>{};

_WeakModel? _modelOf(String brand, String model) {
  final models = _brandModels[brand.trim().toLowerCase()];
  if (models == null) return null;
  final name = model.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
  for (final candidate in models) {
    final rule = _patterns.putIfAbsent(
      candidate,
      () => RegExp(candidate.pattern),
    );
    if (rule.hasMatch(name)) return candidate;
  }
  return null;
}

/// The known weak points of [brand] [model] in [year] (all of the model's
/// when the year is unknown), in the order above.
List<ModelWeakPoint> modelWeakPoints({
  required String brand,
  required String model,
  int? year,
}) {
  final points = _points[_modelOf(brand, model)] ?? const <_Point>[];
  return [
    for (final p in points)
      if (year == null ||
          ((p.from == null || year >= p.from!) &&
              (p.to == null || year <= p.to!)))
        p.point,
  ];
}

/// The weak points of [listing]'s model as checklist items (N.214), shown
/// as their own section, "Pontos fracos deste modelo". A problem marked on
/// one is noted, never a blocker or a repair price.
List<ChecklistItem> weakPointItems(
  Listing listing, {
  AppLanguage language = .portuguese,
}) => [
  for (final point in modelWeakPoints(
    brand: listing.brand,
    model: listing.model,
    year: listing.year,
  ))
    ChecklistItem(
      point.key,
      weakPointTitle(point, language: language),
      weakPointHint(point, language: language),
    ),
];

String weakPointTitle(
  ModelWeakPoint point, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  return switch (point) {
    .frameCorrosion => m.weakFrameCorrosion,
    .steeringBearings => m.weakSteeringBearings,
    .starterSwitch => m.weakStarterSwitch,
    .coolantPipes => m.weakCoolantPipes,
    .r1Gearbox => m.weakR1Gearbox,
    .rearLinkage => m.weakRearLinkage,
    .coolantReservoir => m.weakCoolantReservoir,
    .indicatorRelay => m.weakIndicatorRelay,
    .exhaustCorrosion => m.weakExhaustCorrosion,
    .sideStand => m.weakSideStand,
    .charging => m.weakCharging,
    .rearHub => m.weakRearHub,
  };
}

String weakPointHint(
  ModelWeakPoint point, {
  AppLanguage language = .portuguese,
}) {
  final m = language.messages;
  return switch (point) {
    .frameCorrosion => m.weakFrameCorrosionHint,
    .steeringBearings => m.weakSteeringBearingsHint,
    .starterSwitch => m.weakStarterSwitchHint,
    .coolantPipes => m.weakCoolantPipesHint,
    .r1Gearbox => m.weakR1GearboxHint,
    .rearLinkage => m.weakRearLinkageHint,
    .coolantReservoir => m.weakCoolantReservoirHint,
    .indicatorRelay => m.weakIndicatorRelayHint,
    .exhaustCorrosion => m.weakExhaustCorrosionHint,
    .sideStand => m.weakSideStandHint,
    .charging => m.weakChargingHint,
    .rearHub => m.weakRearHubHint,
  };
}
