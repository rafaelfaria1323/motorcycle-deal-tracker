import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/guide_video.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/maintenance_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/owned_bike_guide.dart';

import 'helpers/session_fixture.dart';

const _title = 'Troca do óleo e do filtro da CB650R';

class _Bikes implements OwnedBikesRepository {
  var lists = 0;

  @override
  Future<List<OwnedBike>> list() async {
    lists++;
    return [
      OwnedBike(
        id: 'b1',
        purchase: OwnedBikeDraft(
          motorcycleId: 'cb650r',
          year: 2025,
          boughtOn: DateTime(2026, 11, 30),
        ),
        brand: 'Honda',
        model: 'CB650R',
        videos: const [
          GuideVideo(
            guide: 'oil',
            language: 'pt',
            videoId: 'aaaaaaaaaaa',
            title: _title,
            durationSeconds: 725,
          ),
        ],
      ),
    ];
  }

  @override
  Future<void> add(OwnedBikeDraft bike) async {}

  @override
  Future<void> update(String id, OwnedBikeDraft bike) async {}

  @override
  Future<void> setOdometer(String id, int km, DateTime on) async {}

  @override
  Future<void> setHandoverDone(String id, Set<String> done) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> addService(String bikeId, ServiceDraft job) async {}

  @override
  Future<void> deleteService(String id) async {}

  @override
  Future<Map<String, int>> eClutchModels() async => const {};
}

void main() {
  tearDown(getIt.reset);

  // N.167: the app opened straight on a bike's guide (the phone restoring
  // the last page) had no bikes loaded, so the guide showed no video.
  testWidgets("a bike's guide loads the bikes itself and shows its video", (
    tester,
  ) async {
    final session = SessionFixture();
    final bikes = _Bikes();
    final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));
    getIt.registerSingleton<OwnedBikesCubit>(cubit);

    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: const OwnedBikeGuide(
          guide: MaintenanceGuide.oil,
          bike: 'Honda CB650R',
          owned: 'b1',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(bikes.lists, 1);
    expect(find.text(_title), findsOneWidget);
    expect(find.text('12:05'), findsOneWidget);
  });
}
