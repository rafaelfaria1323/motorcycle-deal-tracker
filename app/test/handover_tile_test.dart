import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/repositories/owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/cubit/owned_bikes_cubit.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/handover_tile.dart';

import 'helpers/session_fixture.dart';

final _bought = DateTime(2026, 12, 1);

OwnedBike _bike(Set<String> done) => OwnedBike(
  id: 'b1',
  purchase: OwnedBikeDraft(motorcycleId: 'mt07', year: 2021, boughtOn: _bought),
  brand: 'Yamaha',
  model: 'MT-07',
  handoverDone: done,
);

class _Bikes implements OwnedBikesRepository {
  Set<String> done = {'insurance'};

  @override
  Future<List<OwnedBike>> list() async => [_bike(done)];

  @override
  Future<void> setHandoverDone(String id, Set<String> done) async =>
      this.done = done;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(getIt.reset);

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('"Depois da compra" at ${size.width} wide, text x$textScale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = SessionFixture();
      final bikes = _Bikes();
      final cubit = session.track(OwnedBikesCubit(bikes, session.cubit));
      getIt.registerSingleton<OwnedBikesCubit>(cubit);
      await cubit.load();

      await tester.pumpWidget(
        MaterialApp(
          locale: AppLanguage.portuguese.locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appLocales,
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                HandoverTile(
                  bike: cubit.state.bikes.single,
                  today: DateTime(2026, 12, 7),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Depois da compra'), findsOneWidget);
      expect(
        find.text('Feitos: 1 de 7. Registo até 30/01/2027.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Depois da compra'));
      await tester.pumpAndSettle();
      expect(find.text('No dia da entrega'), findsOneWidget);
      final sale = find.text('Declaração de venda');
      await tester.ensureVisible(sale);
      await tester.tap(sale);
      await tester.pumpAndSettle();
      expect(bikes.done, {'insurance', 'sale_note'});
      expect(cubit.state.bikes.single.handoverDone, {'insurance', 'sale_note'});
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hidden once the 90 days are over', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        home: HandoverTile(bike: _bike(const {}), today: DateTime(2027, 3, 2)),
      ),
    );
    expect(find.text('Depois da compra'), findsNothing);
  });
}
