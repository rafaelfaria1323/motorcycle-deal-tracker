import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/core/auth/session_cubit.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_filters.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_sort.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/rider_profile.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/catalog_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/first_minute_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listings_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/first_minute_text.dart';

import '../integration_test/support/interface_fixture.dart';

CatalogModel _model(
  String id, {
  int? cc,
  bool tracked = false,
  bool collected = true,
}) => CatalogModel(
  id: id,
  brand: 'Honda',
  model: id,
  minYear: 2018,
  isTracked: tracked,
  isCollected: collected,
  engineCcMin: cc,
  engineCcMax: cc,
);

class _Catalog extends Fake implements CatalogRepository {
  _Catalog(this.models);

  List<CatalogModel> models;
  bool fail = false;

  @override
  Future<List<CatalogModel>> getModels() async {
    if (fail) throw StateError('offline');
    return models;
  }
}

void main() {
  group('RiderProfile', () {
    test('an A2 licence asks for bikes that are or can be limited', () {
      const profile = RiderProfile(
        licence: .a2,
        budget: 5000,
        district: 'Porto',
      );
      expect(
        profile.filters(),
        const ListingFilters(
          maxPrice: 5000,
          district: 'Porto',
          a2: .restrictable,
        ),
      );
    });

    test('an A licence takes any bike; no budget is any price', () {
      expect(const RiderProfile(licence: .a).filters(), ListingFilters.empty);
    });

    test('an A1 licence rides only the models up to 125 cc', () {
      expect(
        const RiderProfile(licence: .a1).filters(a1Models: ['m-125']),
        const ListingFilters(motorcycleIds: ['m-125']),
      );
    });

    test('the A1 models: collected, with known sizes within 125 cc', () {
      expect(
        a1ModelIds([
          _model('cb125', cc: 125),
          _model('nc750', cc: 745),
          _model('unknown'),
          _model('not-collected', cc: 125, collected: false),
        ]),
        ['cb125'],
      );
    });
  });

  group('first minute text', () {
    test('licences keep their official names', () {
      expect(RiderLicence.values.map(licenceLabel), ['A1', 'A2', 'A']);
    });

    test('budgets in both languages', () {
      expect(budgetLabel(null, language: .portuguese), 'Qualquer');
      expect(
        budgetLabel(5000, language: .portuguese),
        'Até ${Formatters.price(5000)}',
      );
      expect(
        budgetLabel(5000, language: .english),
        'Up to ${Formatters.price(5000, language: .english)}',
      );
    });
  });

  group('FirstMinuteCubit', () {
    late InterfaceListings repository;
    late SessionCubit session;
    late ListingsCubit listings;
    late InterfaceFirstMinute store;
    late _Catalog catalog;
    late FirstMinuteCubit cubit;

    setUp(() {
      repository = InterfaceListings(6);
      session = SessionCubit(const SessionState(), const Stream.empty());
      listings = ListingsCubit(repository, session);
      store = InterfaceFirstMinute(settled: false);
      catalog = _Catalog([_model('nc750', cc: 745), _model('cb125', cc: 125)]);
      cubit = FirstMinuteCubit(store, catalog, listings, session);
    });

    tearDown(() async {
      await cubit.close();
      await listings.close();
      await session.close();
    });

    test('asks a newcomer once, then not again', () async {
      await cubit.load();
      expect(
        cubit.state,
        const FirstMinuteState(asking: true, hasA1Models: true),
      );

      await cubit.answer(const RiderProfile(licence: .a2, budget: 7500));
      expect(cubit.state.asking, isFalse);
      expect(store.settled, isTrue);
      expect(listings.state.filters.a2, A2Fit.restrictable);
      expect(listings.state.filters.maxPrice, 7500);
      expect(listings.state.sort, ListingSort.dealScoreDesc);

      await cubit.load();
      expect(cubit.state.asking, isFalse);
    });

    test('an account that follows a model is not asked', () async {
      final account = SessionCubit(
        const SessionState(userId: 'u1', signedIn: true),
        const Stream.empty(),
      );
      final accountCubit = FirstMinuteCubit(store, catalog, listings, account);
      catalog.models = [_model('nc750', cc: 745, tracked: true)];
      await accountCubit.load();
      expect(accountCubit.state.asking, isFalse);
      await accountCubit.close();
      await account.close();
    });

    test('an anonymous visitor is asked though every model reads as '
        'tracked', () async {
      catalog.models = [
        _model('nc750', cc: 745, tracked: true),
        _model('cb125', cc: 125, tracked: true),
      ];
      await cubit.load();
      expect(cubit.state.asking, isTrue);
    });

    test('quiet when the catalog fails', () async {
      catalog.fail = true;
      await cubit.load();
      expect(cubit.state.asking, isFalse);
      expect(store.settled, isFalse);
    });

    test('an A1 licence without 125s changes nothing', () async {
      catalog.models = [_model('nc750', cc: 745)];
      await cubit.load();
      expect(cubit.state, const FirstMinuteState(asking: true));
      await cubit.answer(const RiderProfile(licence: .a1));
      expect(cubit.state.asking, isTrue);
      expect(store.settled, isFalse);
      expect(listings.state.filters, ListingFilters.empty);
    });

    test('an A1 licence shows the 125s', () async {
      await cubit.load();
      await cubit.answer(const RiderProfile(licence: .a1));
      expect(listings.state.filters.motorcycleIds, ['cb125']);
    });

    test('"Agora não" keeps Ofertas and asks no more', () async {
      await cubit.load();
      await cubit.skip();
      expect(cubit.state.asking, isFalse);
      expect(store.settled, isTrue);
      expect(listings.state.filters, ListingFilters.empty);
    });
  });

  group('the card on Ofertas', () {
    // Each test's fixture registers its cubits; close them outside the
    // test's fake clock, as interface_test does.
    tearDown(getIt.reset);

    Future<InterfaceFixture> open(
      WidgetTester tester, {
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      final fixture = InterfaceFixture(firstMinute: true);
      await fixture.initialize();
      final router = fixture.router();
      addTearDown(router.dispose);
      await tester.pumpWidget(interfaceApp(router, textScale: textScale));
      await tester.pumpAndSettle();
      return fixture;
    }

    testWidgets('three answers, then the best deals for them', (tester) async {
      final fixture = await open(tester);
      final strings = AppLanguage.portuguese.messages;
      expect(find.text(strings.firstMinuteTitle), findsOneWidget);

      final show = find.widgetWithText(FilledButton, strings.firstMinuteShow);
      expect(tester.widget<FilledButton>(show).onPressed, isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(SegmentedButton<RiderLicence>),
          matching: find.text('A2'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(show);
      await tester.tap(show);
      await tester.pumpAndSettle();

      expect(find.text(strings.firstMinuteTitle), findsNothing);
      expect(fixture.listings.state.filters.a2, A2Fit.restrictable);
      expect(fixture.listings.state.sort, ListingSort.dealScoreDesc);
      expect(fixture.firstMinuteStore.settled, isTrue);
    });

    testWidgets('"Agora não" leaves Ofertas as it was', (tester) async {
      final fixture = await open(tester);
      final strings = AppLanguage.portuguese.messages;
      final notNow = find.text(strings.firstMinuteNotNow);
      await tester.ensureVisible(notNow);
      await tester.tap(notNow);
      await tester.pumpAndSettle();
      expect(find.text(strings.firstMinuteTitle), findsNothing);
      expect(fixture.listings.state.filters, ListingFilters.empty);
    });

    testWidgets('fits a narrow screen with enlarged text', (tester) async {
      await open(tester, size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
      expect(
        find.text(AppLanguage.portuguese.messages.firstMinuteTitle),
        findsOneWidget,
      );
    });
  });
}
