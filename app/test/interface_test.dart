import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/router/app_routes.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_colors.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/core/widgets/section_card.dart';
import 'package:motorcycle_deal_tracker/core/widgets/state_message.dart';
import 'package:motorcycle_deal_tracker/features/alerts/domain/entities/listing_alert.dart';
import 'package:motorcycle_deal_tracker/features/alerts/presentation/pages/alerts_page.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/collector_run.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/entities/favourite.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/pages/favourites_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/bike_care_sheet.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/first_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_card_preferences.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_filters.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_sort.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/price_point.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_card_preferences_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/listing_card_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/photo_viewer_args.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/deal_score_badge.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/more_to_check_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/first_minute_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/listing_bottom_bar.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/listing_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/listing_header.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/listing_report_card.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/photo_gallery.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/price_change_tag.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/this_price_card.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/listing_card_preferences_tile.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/guide_video.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/pages/maintenance_guides_page.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/check_ad_entry.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../integration_test/support/interface_fixture.dart';

import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';

void _screen(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(() {
    tester.view
      ..resetDevicePixelRatio()
      ..resetPhysicalSize();
  });
}

Future<GoRouter> _open(
  WidgetTester tester,
  InterfaceFixture fixture, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = false,
  String location = AppRoutes.deals,
}) async {
  _screen(tester, size);
  await fixture.initialize();
  final router = fixture.router(initialLocation: location);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    interfaceApp(router, textScale: textScale, dark: dark),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// Mais › "Cartões dos anúncios", the only way in to the card choices.
final _cardChoices = find.widgetWithText(ListTile, 'Cartões dos anúncios');

Future<GoRouter> _openCardChoices(
  WidgetTester tester,
  InterfaceFixture fixture, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final router = await _open(
    tester,
    fixture,
    size: size,
    textScale: textScale,
    location: AppRoutes.more,
  );
  await _reveal(tester, _cardChoices);
  await tester.tap(_cardChoices);
  await tester.pumpAndSettle();
  return router;
}

Future<void> _toggleCardField(WidgetTester tester, String label) async {
  final field = find.widgetWithText(CheckboxListTile, label);
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
}

Future<void> _swipe(
  WidgetTester tester,
  String id, {
  required bool delete,
  double fraction = 0.7,
}) async {
  final row = find.byKey(ValueKey('swipe-$id'));
  await _reveal(tester, row);
  final rect = tester.getRect(row);
  await tester.dragFrom(
    delete
        ? rect.centerRight - const Offset(24, 0)
        : rect.centerLeft + const Offset(24, 0),
    Offset(rect.width * fraction * (delete ? -1 : 1), 0),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadInterfaceFonts);
  tearDown(getIt.reset);

  for (final scale in [1.0, 1.25]) {
    testWidgets('the count shares the toolbar row at ${scale}x', (
      tester,
    ) async {
      await _open(
        tester,
        InterfaceFixture(total: 45),
        size: const Size(900, 1000),
        textScale: scale,
      );
      final filters = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Filtros'),
      );
      final count = tester.getRect(find.text('40+ anúncios'));
      expect(count.center.dy, closeTo(filters.center.dy, 1));
      expect(count.left, greaterThan(filters.right));
      // Nothing above the toolbar: the ads start at once.
      expect(find.text('Cartões'), findsNothing);
      expect(find.text('Guardar pesquisa'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the count wraps safely on a narrow enlarged screen', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(total: 45),
      size: const Size(320, 720),
      textScale: 2,
    );
    final count = tester.getRect(find.text('40+ anúncios'));
    final filters = tester.getRect(
      find.widgetWithText(OutlinedButton, 'Filtros'),
    );
    expect(count.top, greaterThanOrEqualTo(filters.bottom));
    expect(count.right, lessThanOrEqualTo(300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone fits Filtros and the sort on one row', (tester) async {
    await _open(tester, InterfaceFixture(), size: const Size(360, 800));
    final filters = tester.getRect(
      find.widgetWithText(OutlinedButton, 'Filtros'),
    );
    final sort = tester.getRect(find.byTooltip('Ordenar'));
    expect(sort.center.dy, closeTo(filters.center.dy, 1));
    // The first ad starts in the top quarter of the screen.
    expect(
      tester.getTopLeft(find.byType(ListingCard).first).dy,
      lessThan(800 / 4),
    );
    expect(tester.takeException(), isNull);
  });

  // F.7: back in the app after a while, the ads found since are counted
  // over the list; a tap brings the list to the top and shows them.
  testWidgets('new ads on return, on a narrow enlarged screen', (tester) async {
    final fixture = InterfaceFixture(total: 45);
    await _open(tester, fixture, size: const Size(320, 720), textScale: 2);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();

    Future<void> comeBack() async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    fixture.repository.newSince = 3;
    fixture.now = fixture.now.add(const Duration(minutes: 10));
    await comeBack();
    expect(find.text('3 anúncios novos'), findsNothing);

    fixture.now = fixture.now.add(const Duration(minutes: 30));
    await comeBack();
    final pill = find.text('3 anúncios novos');
    expect(pill, findsOneWidget);
    expect(tester.getRect(pill).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);

    fixture.repository.offsets.clear();
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(pill, findsNothing);
    expect(fixture.repository.offsets, [0]);
    expect(
      find.widgetWithText(OutlinedButton, 'Filtros').hitTestable(),
      findsOneWidget,
    );
  });

  for (final dark in [false, true]) {
    for (final width in [320.0, 390.0, 900.0, 1440.0]) {
      testWidgets('offers fit ${width.toInt()}px, dark=$dark', (tester) async {
        await _open(
          tester,
          InterfaceFixture(),
          size: Size(width, 1000),
          dark: dark,
        );
        expect(find.text('6 anúncios'), findsOneWidget);
        expect(find.byType(ListingCard), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('offers keep enlarged text readable in natural-height cards', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      size: const Size(320, 720),
      textScale: 2,
    );
    await _reveal(
      tester,
      find.byWidgetPredicate(
        (w) => w is ListingCard && w.listing.id == interfaceListing(0).id,
      ),
    );
    expect(find.byType(SliverGrid), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [660.0, 800.0]) {
    testWidgets('two-column cards fit ${width.toInt()}px with larger text', (
      tester,
    ) async {
      await _open(
        tester,
        InterfaceFixture(),
        size: Size(width, 1000),
        textScale: 1.25,
      );
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 1.1, 1.25]) {
    for (final preferences in [
      const ListingCardPreferences.defaults(),
      ListingCardPreferences(ListingCardField.values),
      ListingCardPreferences(const []),
    ]) {
      testWidgets(
        'grid cards fit long names with ${preferences.fields.length} fields at ${scale}x text',
        (tester) async {
          _screen(tester, const Size(660, 1000));
          await tester.pumpWidget(
            MaterialApp(
              locale: AppLanguage.portuguese.locale,
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: appLocales,
              theme: AppTheme.light,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MediaQuery(
                    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                    child: Builder(
                      builder: (context) => Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: 300,
                          height: ListingCard.gridHeight(
                            context,
                            preferences: preferences,
                          ),
                          child: ListingCard(
                            preferences: preferences,
                            listing: Listing(
                              id: 'long-model',
                              source: 'standvirtual',
                              url: 'https://www.standvirtual.com/motos/anuncio/test',
                              brand: 'Harley-Davidson',
                              model: 'Sportster S 1250 Revolution Max',
                              status: ListingStatus.active,
                              sellerType: SellerType.dealer,
                              sellerName: List.filled(
                                8,
                                'Motos e acessórios do Norte',
                              ).join(' '),
                              images: const [],
                              year: 2023,
                              mileage: 123456,
                              price: 12990,
                              initialPrice: 13990,
                              dealScore: 80,
                              riskScore: 10,
                              firstSeenAt: DateTime.utc(2026, 10, 23),
                              publishedAt: DateTime.utc(2026, 4, 3),
                              siteRefreshedAt: DateTime.utc(2026, 10, 24),
                              registrations: 1,
                              serviceBook: true,
                              origin: 'imported',
                              colour: 'blue',
                              warrantyUntil: DateTime.utc(2027, 3, 1),
                              dealerWarrantyMonths: 18,
                              location: 'Vila Nova de Gaia',
                              distanceKm: 128,
                              marketPosition: 11.4,
                            ),
                            onTap: () {},
                            onLongPress: () {},
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Comparar'), findsOneWidget);
          // Whether the price is above or below the median, and the median.
          final position = preferences.shows(ListingCardField.marketPosition)
              ? findsOneWidget
              : findsNothing;
          expect(find.text('11,4 % abaixo da mediana'), position);
          expect(find.textContaining('Mediana nacional (2023, '), position);
          if (preferences.shows(ListingCardField.registrations)) {
            expect(find.text('Primeiro dono'), findsOneWidget);
          }
          if (preferences.shows(ListingCardField.sellerName)) {
            final seller = find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  (widget.data?.startsWith('Stand: ') ?? false),
            );
            expect(tester.widget<Text>(seller).maxLines, 2);
          }
          final card = find.byType(ListingCard);
          expect(
            tester.getSize(card).height,
            ListingCard.gridHeight(
              tester.element(card),
              preferences: preferences,
            ),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('owners and publication can be chosen at ${scale}x text', (
      tester,
    ) async {
      final fixture = InterfaceFixture(signedIn: true);
      final router = await _openCardChoices(
        tester,
        fixture,
        size: const Size(320, 720),
        textScale: scale,
      );
      await _toggleCardField(tester, 'Donos / primeiro dono');
      await _toggleCardField(tester, 'Data de publicação');
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      router.go(AppRoutes.deals);
      await tester.pumpAndSettle();
      final card = find.byType(ListingCard).first;
      await _reveal(tester, card);
      expect(
        find.descendant(of: card, matching: find.text('Primeiro dono')),
        findsOneWidget,
      );
      final published = find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data ==
                  listingAgeText(DateTime.utc(2026, 10, 9)).toUpperCase(),
        ),
      );
      // The age tag on the photo (Stitch), one line.
      expect(published, findsOneWidget);
      expect(tester.widget<Text>(published).maxLines, 1);
      expect(
        fixture.cardPreferencesRepository.value.shows(
          ListingCardField.registrations,
        ),
        isTrue,
      );
      expect(
        fixture.cardPreferencesRepository.value.shows(
          ListingCardField.publishedAt,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('card choices save, cancel and reset at ${scale}x text', (
      tester,
    ) async {
      final fixture = InterfaceFixture(signedIn: true);
      final router = await _openCardChoices(
        tester,
        fixture,
        size: const Size(320, 720),
        textScale: scale,
      );
      await _toggleCardField(tester, 'Quilometragem');
      await _toggleCardField(tester, 'Risk Score');
      expect(fixture.cardPreferencesRepository.saves, 0);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(
        fixture.cardPreferencesRepository.value,
        const ListingCardPreferences.defaults(),
      );

      await tester.tap(_cardChoices);
      await tester.pumpAndSettle();
      await _toggleCardField(tester, 'Quilometragem');
      await _toggleCardField(tester, 'Risk Score');
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      expect(fixture.cardPreferencesRepository.saves, 1);
      expect(
        fixture.cardPreferencesRepository.value.shows(ListingCardField.mileage),
        isFalse,
      );
      router.go(AppRoutes.deals);
      await tester.pumpAndSettle();
      final card = find.byType(ListingCard).first;
      await _reveal(tester, card);
      expect(
        tester.widget<ListingCard>(card).preferences,
        fixture.cardPreferencesRepository.value,
      );
      // Mileage hidden: the year alone under the name.
      expect(
        find.descendant(of: card, matching: find.text('2023')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: _textStarting('2023 · ')),
        findsNothing,
      );
      expect(
        find.descendant(of: card, matching: find.text('Risk Score: 10/100')),
        findsOneWidget,
      );

      router.go(AppRoutes.more);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_cardChoices);
      await tester.pumpAndSettle();
      await tester.tap(_cardChoices);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Repor predefinições'));
      await tester.tap(find.text('Repor predefinições'));
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      expect(
        fixture.cardPreferencesRepository.value,
        const ListingCardPreferences.defaults(),
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 720), 2.0),
  ]) {
    testWidgets(
      'the checklist ends with the model\'s weak points at ${size.width} '
      'wide, text x$textScale (N.214)',
      (tester) async {
        final fixture = InterfaceFixture(signedIn: true);
        fixture.favouritesRepository.values.add(
          Favourite(
            listingId: interfaceListing(0).id,
            createdAt: DateTime.utc(2026, 10, 23),
            listing: interfaceListing(0),
          ),
        );
        await _open(
          tester,
          fixture,
          size: size,
          textScale: textScale,
          location: AppRoutes.favourites,
        );
        final open = find.text('Para a visita');
        await tester.scrollUntilVisible(
          open,
          200,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(open.first);
        await tester.pumpAndSettle();
        final sheet = find
            .descendant(
              of: find.byType(AppSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        Future<void> dragTo(Finder target) async {
          for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
            await tester.drag(sheet, const Offset(0, -150));
            await tester.pumpAndSettle();
          }
        }

        // The section's title, then its points in order.
        await dragTo(find.text('Pontos fracos deste modelo'));
        expect(find.text('Pontos fracos deste modelo'), findsOneWidget);
        await dragTo(find.text('Corrosão no quadro e braço'));
        expect(find.text('Corrosão no quadro e braço'), findsOneWidget);
        await dragTo(find.text('Rolamentos da direção'));
        expect(find.text('Rolamentos da direção'), findsOneWidget);
        // The 2023 MT-07: the starter switch was the 2014-2017 bike's.
        expect(find.text('Botão e relé de arranque'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'saved choices apply to favourites without hiding essential state',
    (tester) async {
      final fixture = InterfaceFixture(signedIn: true);
      fixture.cardPreferencesRepository.value = ListingCardPreferences(const [
        ListingCardField.riskScore,
        ListingCardField.registrations,
        ListingCardField.publishedAt,
      ]);
      fixture.favouritesRepository.values.add(
        Favourite(
          listingId: interfaceListing(0).id,
          createdAt: DateTime.utc(2026, 10, 23),
          listing: interfaceListing(0),
          note: 'Ver no sábado',
        ),
      );
      await _open(tester, fixture, location: AppRoutes.favourites);
      final card = find.byType(ListingCard);
      expect(
        find.descendant(of: card, matching: find.text('Yamaha MT-07')),
        findsOneWidget,
      );
      expect(find.text('Risk Score: 10/100'), findsOneWidget);
      expect(find.text('Primeiro dono'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data ==
                  listingAgeText(DateTime.utc(2026, 10, 9)).toUpperCase(),
        ),
        findsOneWidget,
      );
      expect(find.byType(DealScoreBadge), findsNothing);
      expect(find.byType(PriceChangeTag), findsNothing);
      expect(_textStarting('2023 · '), findsNothing);
      expect(find.byIcon(Icons.place_outlined), findsNothing);
      // The card's star, not the Favoritos tab's (F.9).
      expect(
        find.descendant(of: card, matching: find.byIcon(Icons.star)),
        findsOneWidget,
      );
      expect(find.text('Ver no sábado'), findsOneWidget);

      await getIt<ListingCardPreferencesCubit>().save(
        const ListingCardPreferences.defaults(),
      );
      await tester.pumpAndSettle();
      expect(_textStarting('2023 · '), findsOneWidget);
      expect(find.byType(DealScoreBadge), findsOneWidget);
      expect(find.byType(PriceChangeTag), findsOneWidget);
      expect(find.text('Risk Score: 10/100'), findsNothing);
      expect(find.text('Primeiro dono'), findsNothing);
    },
  );

  testWidgets(
    'a card with no optional fields retains removed and comparison controls',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: AppLanguage.portuguese.locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appLocales,
          theme: AppTheme.light,
          home: Scaffold(
            body: ListingCard(
              preferences: ListingCardPreferences(const []),
              listing: const Listing(
                id: 'removed',
                source: 'olx',
                url: 'https://example.pt/removed',
                brand: 'Yamaha',
                model: 'MT-07',
                status: ListingStatus.removed,
                sellerType: SellerType.private,
                images: [],
                price: 6500,
                myColour: true,
              ),
              favourite: true,
              onLongPress: () {},
            ),
          ),
        ),
      );
      expect(find.text('Yamaha MT-07'), findsOneWidget);
      expect(find.text('Removido'), findsOneWidget);
      expect(find.text('Comparar'), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.text('Cor preferida'), findsNothing);
      expect(find.text('OLX'), findsNothing);
    },
  );

  testWidgets('a card shows Honda\'s E-Clutch in green (N.135)', (
    tester,
  ) async {
    Future<void> pump({required bool eClutch}) => tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: Scaffold(
          body: ListingCard(
            preferences: ListingCardPreferences(const []),
            listing: Listing(
              id: 'ec',
              source: 'standvirtual',
              url: 'https://example.pt/ec',
              brand: 'Honda',
              model: 'CB650R',
              status: ListingStatus.active,
              sellerType: SellerType.dealer,
              images: const [],
              price: 7900,
              year: 2024,
              eClutch: eClutch,
            ),
            favourite: false,
            onLongPress: () {},
          ),
        ),
      ),
    );

    await pump(eClutch: true);
    expect(find.text('E-Clutch'), findsOneWidget);
    expect(find.byIcon(Icons.settings_suggest_outlined), findsOneWidget);
    await pump(eClutch: false);
    expect(find.text('E-Clutch'), findsNothing);
  });

  testWidgets(
    'card preference load and save errors are visible and retryable',
    (tester) async {
      final fixture = InterfaceFixture(signedIn: true);
      fixture.cardPreferencesRepository.failReads = true;
      await _open(tester, fixture, location: AppRoutes.more);
      await _reveal(tester, _cardChoices);
      const loadError =
          'Não foi possível carregar as suas escolhas. Tente novamente.';
      expect(
        find.descendant(of: _cardChoices, matching: find.text(loadError)),
        findsOneWidget,
      );
      await tester.tap(_cardChoices);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppSheet),
          matching: find.text(loadError),
        ),
        findsOneWidget,
      );
      fixture.cardPreferencesRepository.failReads = false;
      final retry = find.descendant(
        of: find.byType(AppSheet),
        matching: find.text('Tentar novamente'),
      );
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      await _toggleCardField(tester, 'Quilometragem');
      fixture.cardPreferencesRepository.failWrites = true;
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text(
          'Não foi possível guardar as suas escolhas. Tente novamente.',
        ),
      );
      expect(
        find.text(
          'Não foi possível guardar as suas escolhas. Tente novamente.',
        ),
        findsOneWidget,
      );
      expect(fixture.cardPreferencesRepository.saves, 0);
      fixture.cardPreferencesRepository.failWrites = false;
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      expect(find.byType(AppSheet), findsNothing);
      expect(fixture.cardPreferencesRepository.saves, 1);
    },
  );

  testWidgets(
    'anonymous visitors keep default cards and are asked to sign in',
    (tester) async {
      final fixture = InterfaceFixture();
      await _open(tester, fixture, location: AppRoutes.more);
      await _reveal(tester, _cardChoices);
      expect(tester.widget<ListTile>(_cardChoices).enabled, isFalse);
      expect(
        find.descendant(
          of: _cardChoices,
          matching: find.text('Disponível com sessão iniciada'),
        ),
        findsOneWidget,
      );
      unawaited(showListingCardPreferences(tester.element(_cardChoices)));
      await tester.pumpAndSettle();
      expect(
        find.text('Inicie sessão para personalizar os cartões dos anúncios.'),
        findsOneWidget,
      );
      expect(find.byType(AppSheet), findsNothing);
      expect(fixture.cardPreferencesRepository.saves, 0);
    },
  );

  testWidgets('signing out closes an open card draft and clears its choices', (
    tester,
  ) async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    final fixture = InterfaceFixture(signedIn: true, userChanges: users.stream);
    await _openCardChoices(tester, fixture);
    await _toggleCardField(tester, 'Risk Score');
    users.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);
    expect(getIt<ListingCardPreferencesCubit>().state.userId, isNull);
    expect(
      getIt<ListingCardPreferencesCubit>().state.preferences,
      const ListingCardPreferences.defaults(),
    );
    expect(fixture.cardPreferencesRepository.saves, 0);
  });

  for (final lateSave in [false, true]) {
    testWidgets(
      'card dialog keeps the page beneath during ${lateSave ? 'a late save' : 'an account switch'}',
      (tester) async {
        final users = StreamController<User?>();
        addTearDown(users.close);
        final fixture = InterfaceFixture(
          signedIn: true,
          userChanges: users.stream,
        );
        final pendingSave = Completer<void>();
        if (lateSave) {
          fixture.cardPreferencesRepository.saveDelay = pendingSave.future;
        }
        final router = await _open(tester, fixture, location: AppRoutes.more);
        router.go(AppRoutes.favourites);
        await tester.pumpAndSettle();
        unawaited(
          showListingCardPreferences(
            tester.element(find.byType(FavouritesPage)),
          ),
        );
        await tester.pumpAndSettle();

        if (lateSave) {
          await _toggleCardField(tester, 'Quilometragem');
          await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
          await tester.pump();
          await tester.tapAt(const Offset(2, 2));
          await tester.pump();
          pendingSave.complete();
        } else {
          users.add(
            const User(
              id: 'another-user',
              appMetadata: {},
              userMetadata: {},
              aud: 'authenticated',
              createdAt: '2026-10-25T00:00:00Z',
            ),
          );
        }
        await tester.pumpAndSettle();
        expect(find.byType(AppSheet), findsNothing);
        expect(find.byType(FavouritesPage), findsOneWidget);
        // Favoritos is a tab since F.9: the page stays where it was.
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.favourites,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the compared bikes\' names stay pinned over the rows (N.180)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.compare([
        interfaceListing(0).id,
        interfaceListing(1).id,
      ]),
      // Short enough that the rows scroll the photos away.
      size: const Size(390, 640),
    );
    final name = find.text('Yamaha MT-07 2023');
    expect(name, findsOneWidget);
    final top = tester.getRect(name).top;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    // The photos went up; the names now sit right under the bar.
    expect(find.byTooltip('Retirar da comparação').hitTestable(), findsNothing);
    final pinned = tester.getRect(name);
    expect(pinned.top, lessThan(top));
    expect(pinned.top, greaterThanOrEqualTo(68));
    expect(find.text('Honda CB650R 2023').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the comparison shows score badges and names empty rows once '
      '(N.189)', (tester) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.compare([
        interfaceListing(0).id,
        interfaceListing(1).id,
      ]),
    );
    expect(find.byType(DealScoreBadge), findsNWidgets(2));
    expect(find.text('Baixo (10)'), findsNWidgets(2));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sem dados em nenhum: ', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Face ao mercado'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('comparison has a visible control and does not open the ad', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    final router = await _open(tester, fixture);
    final compare = find.byTooltip('Comparar').first;
    await _reveal(tester, compare);
    List<ListingCard> cards() =>
        tester.widgetList<ListingCard>(find.byType(ListingCard)).toList();
    final before = cards();
    expect(before.length, greaterThan(1));
    await tester.tap(compare);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, [interfaceListing(0).id]);
    // Only the picked card is rebuilt; the others keep their widgets.
    final after = cards();
    expect(after.first.selected, isTrue);
    expect(identical(after.first, before.first), isFalse);
    for (var i = 1; i < before.length && i < after.length; i++) {
      expect(identical(after[i], before[i]), isTrue, reason: 'card $i');
    }
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.deals);
    expect(find.text('Comparar (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Retirar da comparação').first);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, isEmpty);
    expect(find.text('Comparar (1)'), findsNothing);

    await tester.longPress(find.text('Matosinhos, a 8 km').first);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, [interfaceListing(0).id]);
    await tester.longPress(find.text('Matosinhos, a 8 km').first);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, isEmpty);

    await tester.tap(find.text('Matosinhos, a 8 km').first);
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetailPage), findsOneWidget);
  });

  testWidgets('the labelled save action keeps the current criteria', (
    tester,
  ) async {
    final fixture = InterfaceFixture(emptySearches: true);
    await _open(tester, fixture);
    // Nothing chosen, nothing to save.
    expect(find.widgetWithText(TextButton, 'Guardar pesquisa'), findsNothing);
    await fixture.listings.applyFilters(
      const ListingFilters(activeOnly: false),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Guardar pesquisa'), findsNothing);
    await fixture.listings.applyFilters(const ListingFilters(maxPrice: 7000));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(TextButton, 'Guardar pesquisa');
    await _reveal(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Até sete mil');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(fixture.searchesRepository.values.single.name, 'Até sete mil');
    expect(fixture.searchesRepository.values.single.filters.maxPrice, 7000);
    // Saved: nothing left to save, so the same search can't be saved twice.
    expect(find.widgetWithText(TextButton, 'Guardar pesquisa'), findsNothing);
    expect(
      find.widgetWithText(TextButton, 'Pesquisa guardada'),
      findsOneWidget,
    );
  });

  testWidgets('a gone favourite saves the search for a similar bike', (
    tester,
  ) async {
    final fixture = InterfaceFixture(signedIn: true, emptySearches: true);
    final live = interfaceListing(0, motorcycleId: 'mt07');
    final gone = interfaceListing(
      1,
      status: ListingStatus.removed,
      motorcycleId: 'cb650r',
    );
    fixture.favouritesRepository.values.addAll([
      Favourite(
        listingId: live.id,
        createdAt: DateTime.utc(2026, 10, 23),
        listing: live,
      ),
      Favourite(
        listingId: gone.id,
        createdAt: DateTime.utc(2026, 10, 23),
        listing: gone,
      ),
    ]);
    await _open(tester, fixture, location: AppRoutes.favourites);
    // Only the gone one offers it.
    final similar = find.widgetWithText(
      TextButton,
      'Avisar-me de uma parecida',
    );
    await _reveal(tester, similar);
    expect(similar, findsOneWidget);
    await tester.tap(similar);
    await tester.pumpAndSettle();
    expect(find.text('Parecida com Honda CB650R 2023'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final saved = fixture.searchesRepository.values.single;
    expect(saved.name, 'Parecida com Honda CB650R 2023');
    // 6 500 € + 10 %, up to 7 250; 13 000 km + 30 %, up to 17 000.
    expect(
      saved.filters,
      const ListingFilters(
        motorcycleIds: ['cb650r'],
        minYear: 2022,
        maxYear: 2024,
        maxPrice: 7250,
        maxMileage: 17000,
      ),
    );
    expect(find.text('Pesquisa guardada'), findsOneWidget);

    // A second tap finds it saved and says so.
    await tester.tap(similar);
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved search applied in Ofertas shows as saved', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture);
    await fixture.searches.load();
    await fixture.listings.applyFilters(
      fixture.searchesRepository.values.single.filters,
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Guardar pesquisa'), findsNothing);
    expect(
      find.widgetWithText(TextButton, 'Pesquisa guardada'),
      findsOneWidget,
    );

    await fixture.listings.applyFilters(const ListingFilters(maxPrice: 7000));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Guardar pesquisa'), findsOneWidget);
  });

  testWidgets('sort labels and removable filters still drive the query', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture);
    await fixture.listings.applyFilters(
      const ListingFilters(maxPrice: 7000, minYear: 2022),
    );
    await tester.pumpAndSettle();

    final year = find.widgetWithText(InputChip, 'desde 2022');
    await _reveal(tester, year);
    await tester.tap(
      find.descendant(of: year, matching: find.byTooltip('Remover filtro')),
    );
    await tester.pumpAndSettle();
    expect(fixture.listings.state.filters.minYear, isNull);
    expect(fixture.listings.state.filters.maxPrice, 7000);

    await _reveal(tester, find.byTooltip('Ordenar'));
    await tester.tap(find.byTooltip('Ordenar'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.ancestor(
        of: find.text('Preço mais baixo'),
        matching: find.byType(CheckedPopupMenuItem<ListingSort>),
      ),
    );
    await tester.pumpAndSettle();
    expect(fixture.repository.lastSort, ListingSort.priceAsc);
    expect(find.text('Preço mais baixo'), findsOneWidget);
  });

  testWidgets('scrolling still loads the next page without duplicates', (
    tester,
  ) async {
    final fixture = InterfaceFixture(total: 45);
    await _open(tester, fixture);
    expect(find.text('40+ anúncios'), findsOneWidget);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -18000),
      10000,
    );
    await tester.pumpAndSettle();
    expect(fixture.repository.offsets, [0, 40]);
    expect(fixture.listings.state.listings, hasLength(45));
    expect(
      fixture.listings.state.listings.map((l) => l.id).toSet(),
      hasLength(45),
    );
    expect(fixture.listings.state.hasMore, isFalse);
  });

  testWidgets('an error retains its retry action', (tester) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture);
    fixture.repository.fail = true;
    await fixture.listings.load();
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar as ofertas'), findsOneWidget);

    fixture.repository.fail = false;
    final retry = find.text('Tentar novamente');
    await _reveal(tester, retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.byType(ListingCard), findsWidgets);
  });

  testWidgets('without the database, Ofertas shows the saved list, '
      'dated, and fits narrow with large text (N.201)', (tester) async {
    final fixture = InterfaceFixture(
      savedPage: FirstPage(
        listings: [interfaceListing(0), interfaceListing(1)],
        motorcycles: const [],
        savedAt: DateTime(2026, 12, 3, 18, 5),
      ),
    );
    fixture.repository.fail = true;
    await _open(tester, fixture, size: const Size(320, 720), textScale: 2);

    expect(
      find.text(
        'A mostrar a lista guardada a 03/12/2026 às 18:05: '
        'sem resposta da base de dados.',
      ),
      findsOneWidget,
    );
    expect(find.text('Não foi possível carregar as ofertas'), findsNothing);
    expect(tester.takeException(), isNull);

    fixture.repository.fail = false;
    final refresh = find.widgetWithText(TextButton, 'Atualizar');
    await _reveal(tester, refresh);
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(find.textContaining('lista guardada'), findsNothing);
    expect(find.byType(ListingCard), findsWidgets);
  });

  testWidgets('empty offers say what to do, without controls (N.176)', (
    tester,
  ) async {
    await _open(tester, InterfaceFixture(total: 0));
    expect(find.text('Ainda não há anúncios'), findsOneWidget);
    expect(
      find.text(
        'Siga um modelo e os anúncios aparecem aqui depois da próxima recolha.',
      ),
      findsOneWidget,
    );
    expect(find.text('Escolher modelos'), findsOneWidget);
    expect(find.textContaining('Próxima recolha:'), findsOneWidget);
    expect(find.text('Filtros'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a compact offers error can still be scrolled and retried', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture, size: const Size(320, 480), textScale: 2);
    fixture.repository.fail = true;
    await fixture.listings.load();
    await tester.pumpAndSettle();
    final retry = find.text('Tentar novamente');
    await _reveal(tester, retry);
    fixture.repository.fail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(fixture.repository.offsets, [0, 0]);
    expect(find.text('Não foi possível carregar as ofertas'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('"Nova pesquisa" fits inside the bar at ${scale}x text', (
      tester,
    ) async {
      final fixture = InterfaceFixture();
      await _open(
        tester,
        fixture,
        textScale: scale,
        location: AppRoutes.searches,
      );
      final newSearch = find.widgetWithText(FilledButton, 'Nova pesquisa');
      final bar = tester.getRect(
        find.ancestor(of: newSearch, matching: find.byType(AppBar)),
      );
      final button = tester.getRect(newSearch);
      expect(button.top, greaterThanOrEqualTo(bar.top));
      expect(button.bottom, lessThanOrEqualTo(bar.bottom));
      expect(button.right, lessThanOrEqualTo(bar.right - 16));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('saved search title opens its results', (tester) async {
    final fixture = InterfaceFixture();
    final router = await _open(tester, fixture, location: AppRoutes.searches);
    expect(find.text('3 anúncios encontrados'), findsOneWidget);
    await tester.tap(find.text(fixture.searchesRepository.values.first.name!));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.deals);
    expect(fixture.listings.state.filters.maxPrice, 7000);
    expect(fixture.listings.state.filters.minYear, 2022);
  });

  testWidgets('a saved search card shows its criteria and alerts', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    final router = await _open(tester, fixture, location: AppRoutes.searches);
    expect(find.text('Pesquisa 1'), findsOneWidget);
    expect(find.textContaining('desde 2022'), findsOneWidget);
    expect(find.text('Novos anúncios · Baixas de preço'), findsOneWidget);

    await tester.tap(find.text('Novos anúncios · Baixas de preço'));
    await tester.pumpAndSettle();
    expect(find.text('Editar pesquisa'), findsOneWidget);
    final cancel = find.text('Cancelar');
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.text('Editar pesquisa'), findsNothing);

    final results = find.text('Ver resultados');
    await _reveal(tester, results);
    await tester.tap(results);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.deals);
    expect(fixture.listings.state.filters.minYear, 2022);
  });

  testWidgets('saved search actions fit narrow screens with enlarged text', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(
      tester,
      fixture,
      location: AppRoutes.searches,
      size: const Size(320, 720),
      textScale: 2,
    );
    final options = find.byTooltip('Opções da pesquisa');
    await _reveal(tester, options);
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(find.text('Editar pesquisa'), findsOneWidget);
    expect(find.text('Eliminar pesquisa'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Eliminar pesquisa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(fixture.searchesRepository.values, hasLength(1));
  });

  testWidgets('empty searches have one clear create action', (tester) async {
    await _open(
      tester,
      InterfaceFixture(emptySearches: true),
      location: AppRoutes.searches,
    );
    expect(find.text('Nova pesquisa'), findsOneWidget);
  });

  for (final fail in [false, true]) {
    testWidgets(
      'saved search swipe editing ${fail ? 'reports failure' : 'saves'}',
      (tester) async {
        final fixture = InterfaceFixture();
        await _open(tester, fixture, location: AppRoutes.searches);
        final original = fixture.searchesRepository.values.single.name;
        await _swipe(tester, 'search-1', delete: false);
        expect(find.text('Editar pesquisa'), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField),
          'A minha próxima mota',
        );
        fixture.searchesRepository.failWrites = fail;
        final save = find.widgetWithText(FilledButton, 'Guardar');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          fixture.searchesRepository.values.single.name,
          fail ? original : 'A minha próxima mota',
        );
        expect(
          find.text(
            fail
                ? 'Não foi possível atualizar a pesquisa'
                : 'Pesquisa atualizada',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('search-1')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('cancelled search swipes keep the card and can be used again', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture, location: AppRoutes.searches);
    final original = fixture.searchesRepository.values.single.name;
    await _swipe(tester, 'search-1', delete: false);
    await tester.enterText(find.byType(TextFormField), 'Não guardar');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(fixture.searchesRepository.values.single.name, original);
    await _swipe(tester, 'search-1', delete: true);
    expect(find.text('Eliminar pesquisa?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(fixture.searchesRepository.values, hasLength(1));
    expect(find.byKey(const ValueKey('search-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search swipe deletion preserves the other card and its actions',
    (tester) async {
      final fixture = InterfaceFixture();
      await fixture.searchesRepository.create(
        name: 'Outra pesquisa',
        filters: const ListingFilters(minYear: 2021),
      );
      await _open(tester, fixture, location: AppRoutes.searches);
      await _swipe(tester, 'search-1', delete: true);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(fixture.searchesRepository.values.single.id, 'search-2');
      expect(find.byKey(const ValueKey('search-1')), findsNothing);
      await _swipe(tester, 'search-2', delete: false);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Outra pesquisa',
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failed search swipe deletion keeps the search and shows why', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture, location: AppRoutes.searches);
    fixture.searchesRepository.failWrites = true;
    await _swipe(tester, 'search-1', delete: true);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(fixture.searchesRepository.values, hasLength(1));
    expect(find.byKey(const ValueKey('search-1')), findsOneWidget);
    expect(find.text('Não foi possível eliminar a pesquisa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final alerts in [false, true]) {
    testWidgets('a short ${alerts ? 'alert' : 'search'} swipe does nothing', (
      tester,
    ) async {
      final fixture = InterfaceFixture();
      await _open(
        tester,
        fixture,
        location: alerts ? AppRoutes.alerts : AppRoutes.searches,
      );
      await _swipe(
        tester,
        alerts ? 'alert-0' : 'search-1',
        delete: true,
        fraction: 0.15,
      );
      expect(find.byType(AppSheet), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(fixture.alertsRepository.dismissed, isEmpty);
      expect(fixture.searchesRepository.values, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('alert swipe deletion clears the badge without erasing history', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture, location: AppRoutes.alerts);
    for (var i = 0; i < 3; i++) {
      await _swipe(tester, 'alert-$i', delete: true);
      expect(find.text('Eliminar alerta?'), findsOneWidget);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('alert-$i')), findsNothing);
      expect(fixture.alerts.state.unreadCount, 2 - i);
      expect(fixture.alertsRepository.dismissed, contains('alert-$i'));
    }
    await fixture.alerts.load();
    await tester.pumpAndSettle();
    expect(find.text('Ainda não tem alertas'), findsOneWidget);
    expect(fixture.alertsRepository.values, hasLength(3));
    expect(fixture.searchesRepository.values, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cancelled and failed alert swipes keep their unread notification',
    (tester) async {
      final fixture = InterfaceFixture();
      await _open(tester, fixture, location: AppRoutes.alerts);
      fixture.alertsRepository.failDismiss = true;
      await _swipe(tester, 'alert-0', delete: true);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(fixture.alertsRepository.dismissed, isEmpty);
      await _swipe(tester, 'alert-0', delete: true);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível eliminar o alerta'), findsOneWidget);
      expect(find.byKey(const ValueKey('alert-0')), findsOneWidget);
      expect(fixture.alerts.state.unreadCount, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a pending alert dismissal can finish after leaving the app', (
    tester,
  ) async {
    final saved = Completer<void>();
    final fixture = InterfaceFixture();
    fixture.alertsRepository.dismissDelay = saved.future;
    await _open(tester, fixture, location: AppRoutes.alerts);
    await _swipe(tester, 'alert-0', delete: true);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(fixture.alerts.state.unreadCount, 3);
    await tester.pumpWidget(const SizedBox.shrink());
    saved.complete();
    await tester.pumpAndSettle();
    expect(fixture.alerts.state.unreadCount, 2);
    expect(fixture.alertsRepository.dismissed, contains('alert-0'));
    expect(tester.takeException(), isNull);
  });

  for (final menu in [false, true]) {
    testWidgets(
      'an alert can edit its source search by ${menu ? 'menu' : 'swipe'}',
      (tester) async {
        final fixture = InterfaceFixture();
        await _open(tester, fixture, location: AppRoutes.alerts);
        if (menu) {
          final options = find.descendant(
            of: find.byKey(const ValueKey('alert-0')),
            matching: find.byTooltip('Opções do alerta'),
          );
          await tester.ensureVisible(options);
          await tester.tap(options);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Editar pesquisa'));
          await tester.pumpAndSettle();
        } else {
          await _swipe(tester, 'alert-0', delete: false);
        }
        expect(find.text('Editar pesquisa'), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller!
              .text,
          fixture.searchesRepository.values.single.name,
        );
        await tester.enterText(
          find.byType(TextFormField),
          'MT-07 para a garagem',
        );
        final save = find.widgetWithText(FilledButton, 'Guardar');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          fixture.searchesRepository.values.single.name,
          'MT-07 para a garagem',
        );
        expect(
          fixture.alerts.state.alerts
              .firstWhere((alert) => alert.id == 'alert-0')
              .searchName,
          'MT-07 para a garagem',
        );
        expect(find.textContaining('MT-07 para a garagem'), findsOneWidget);
        expect(fixture.alertsRepository.dismissed, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'alerts without a search only expose deletion, including large text',
    (tester) async {
      final fixture = InterfaceFixture();
      await _open(
        tester,
        fixture,
        location: AppRoutes.alerts,
        size: const Size(320, 720),
        textScale: 2,
        dark: true,
      );
      await _swipe(tester, 'alert-1', delete: false);
      expect(find.byType(TextFormField), findsNothing);
      final options = find.descendant(
        of: find.byKey(const ValueKey('alert-1')),
        matching: find.byTooltip('Opções do alerta'),
      );
      await tester.ensureVisible(options);
      await tester.tap(options);
      await tester.pumpAndSettle();
      expect(find.text('Editar pesquisa'), findsNothing);
      await tester.tap(find.text('Eliminar alerta'));
      await tester.pumpAndSettle();
      expect(find.text('Eliminar alerta?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(fixture.alertsRepository.dismissed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final offline in [false, true]) {
    testWidgets(
      'source editing reports a ${offline ? 'failed load' : 'deleted search'}',
      (tester) async {
        final fixture = InterfaceFixture();
        await _open(tester, fixture, location: AppRoutes.alerts);
        if (offline) {
          fixture.searchesRepository.failReads = true;
        } else {
          fixture.searchesRepository.values.clear();
        }
        await _swipe(tester, 'alert-0', delete: false);
        expect(find.byType(TextFormField), findsNothing);
        expect(
          find.text(
            offline
                ? 'Não foi possível carregar a pesquisa deste alerta'
                : 'A pesquisa deste alerta já não existe',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('alert-0')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('alerts remain readable and can all be marked read', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(
      tester,
      fixture,
      location: AppRoutes.alerts,
      size: const Size(320, 720),
      textScale: 2,
    );
    await _reveal(tester, find.text('3 alertas por ler'));
    expect(find.text('3 alertas por ler'), findsOneWidget);
    await tester.tap(find.byTooltip('Marcar todos como lidos'));
    await tester.pumpAndSettle();
    expect(fixture.alertsRepository.allRead, isTrue);
    expect(find.text('Tudo lido'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening an alert marks it read and opens the correct ad', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture, location: AppRoutes.alerts);
    final title = find.text('NOVO ANÚNCIO');
    await _reveal(tester, title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(fixture.alertsRepository.markedRead, ['alert-0']);
    expect(
      tester
          .widget<ListingDetailPage>(find.byType(ListingDetailPage))
          .listingId,
      interfaceListing(0).id,
    );
  });

  testWidgets('alert kinds filter the list and keep the badge (F.6)', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(
      tester,
      fixture,
      location: AppRoutes.alerts,
      size: const Size(320, 720),
      textScale: 2,
    );
    // The alerts' own list.
    final list = find
        .descendant(
          of: find.byType(AlertsPage),
          matching: find.byType(Scrollable),
        )
        .first;
    Future<void> choose(String kind) async {
      final chip = find.widgetWithText(ChoiceChip, kind);
      await tester.scrollUntilVisible(chip, 200, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await choose('Baixas de preço');
    expect(fixture.alerts.state.alerts.map((alert) => alert.id), ['alert-1']);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('alert-1')),
      200,
      scrollable: list,
    );
    expect(find.byKey(const ValueKey('alert-1')), findsOneWidget);

    await choose('Removidos');
    expect(find.text('Não há alertas deste tipo.'), findsOneWidget);
    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(fixture.alerts.state.alerts, hasLength(3));
    await tester.scrollUntilVisible(
      find.text('3 alertas por ler'),
      -200,
      scrollable: list,
    );
    expect(find.text('3 alertas por ler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting the read alerts keeps the unread ones (F.6)', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    final values = fixture.alertsRepository.values;
    values[0] = values[0].copyWith(readAt: DateTime(2026, 10, 23, 12));
    await _open(tester, fixture, location: AppRoutes.alerts);
    final deleteRead = find.widgetWithIcon(
      IconButton,
      Icons.delete_sweep_outlined,
    );
    expect(find.text('2 alertas por ler'), findsOneWidget);

    fixture.alertsRepository.failDismiss = true;
    await tester.tap(find.byTooltip('Eliminar os lidos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível eliminar os alertas lidos'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('alert-0')), findsOneWidget);
    // Snack bars queue: let this one go before the next.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    fixture.alertsRepository.failDismiss = false;
    await tester.tap(find.byTooltip('Eliminar os lidos'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar os alertas lidos?'), findsOneWidget);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('1 alerta eliminado'), findsOneWidget);
    expect(fixture.alertsRepository.dismissed, {'alert-0'});
    expect(find.byKey(const ValueKey('alert-0')), findsNothing);
    expect(fixture.alerts.state.alerts, hasLength(2));
    expect(find.text('2 alertas por ler'), findsOneWidget);
    // Nothing read is left to delete.
    expect(tester.widget<IconButton>(deleteRead).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('more alerts load as the list scrolls (F.6)', (tester) async {
    final fixture = InterfaceFixture();
    fixture.alertsRepository.values.addAll([
      for (var i = 0; i < 50; i++)
        ListingAlert(
          id: 'older-$i',
          type: AlertType.newListing,
          listing: interfaceListing(i % 6),
          createdAt: DateTime(2026, 10, 22, 20).subtract(Duration(minutes: i)),
        ),
    ]);
    await _open(tester, fixture, location: AppRoutes.alerts);
    expect(fixture.alerts.state.alerts, hasLength(40));
    expect(fixture.alerts.state.hasMore, isTrue);
    expect(find.text('53 alertas por ler'), findsOneWidget);

    await _reveal(tester, find.byKey(const ValueKey('older-49')));
    expect(fixture.alerts.state.alerts, hasLength(53));
    expect(fixture.alerts.state.hasMore, isFalse);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigation adapts between mobile, tablet and desktop', (
    tester,
  ) async {
    final router = await _open(tester, InterfaceFixture());
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Favoritos'),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(find.byType(FavouritesPage), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    // Pesquisas has its own tab (F.12).
    await tester.tap(
      find
          .descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Pesquisas'),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Novos anúncios e descidas de preço que correspondem aos seus critérios.',
      ),
      findsOneWidget,
    );
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.searches);

    tester.view.physicalSize = const Size(900, 1000);
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isFalse,
    );
    tester.view.physicalSize = const Size(1440, 1000);
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isTrue,
    );
    expect(
      find.text(
        'Novos anúncios e descidas de preço que correspondem aos seus critérios.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final admin in [false, true]) {
    testWidgets('Mais shows administration only to admins (admin: $admin)', (
      tester,
    ) async {
      await _open(
        tester,
        InterfaceFixture(signedIn: true, admin: admin),
        location: AppRoutes.more,
      );
      // Group labels in sentence case, no eyebrow over the headline (N.178).
      expect(find.text('MAIS'), findsNothing);
      await _reveal(tester, find.text('Recolha de dados'));
      // To the end of the list, past the last section.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(find.text('Administração'), admin ? findsOneWidget : findsNothing);
      expect(
        find.text('Contas e convites'),
        admin ? findsOneWidget : findsNothing,
      );
      // The data quality is in "Estado da recolha" now (F.5).
      expect(find.text('Qualidade dos dados'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  // Anyone may see how close the estimates came (N.197), at 2x text on a
  // narrow phone too: the month ended leads, the one filling is marked.
  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets(
      'Mais opens the estimates\' accuracy (${size.width}, ${textScale}x)',
      (tester) async {
        await _open(
          tester,
          InterfaceFixture(),
          location: AppRoutes.more,
          size: size,
          textScale: textScale,
        );
        final row = find.text('Quão certas são as estimativas');
        await _reveal(tester, row);
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('metade das 120 motas que provavelmente'),
          findsOneWidget,
        );
        // The list is lazy: on a small screen the months are further down.
        await _reveal(tester, find.textContaining('(até agora)'));
        expect(find.textContaining('(até agora)'), findsOneWidget);
        await _reveal(tester, find.text('O que este número não diz'));
        expect(tester.takeException(), isNull);
      },
    );
  }

  CollectorRun runEnded(Duration ago, String status) {
    final finished = DateTime.now().subtract(ago);
    return CollectorRun(
      status: status,
      startedAt: finished.subtract(const Duration(minutes: 5)),
      finishedAt: finished,
    );
  }

  ListTile collectionTile(WidgetTester tester, String title) =>
      tester.widget<ListTile>(
        find.ancestor(of: find.text(title), matching: find.byType(ListTile)),
      );

  testWidgets('Mais says when the last collection was and the next is', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(
        signedIn: true,
        latestRun: runEnded(const Duration(hours: 2), 'ok'),
      ),
      location: AppRoutes.more,
    );
    await _reveal(tester, find.text('Última recolha há 2 h'));
    expect(find.textContaining('Próxima recolha: '), findsOneWidget);
    final tile = collectionTile(tester, 'Última recolha há 2 h');
    expect(tile.tileColor, isNull);
    // Only admins go on to the runs.
    expect(tile.onTap, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an anonymous session hears only the next collection', (
    tester,
  ) async {
    await _open(tester, InterfaceFixture(), location: AppRoutes.more);
    await _reveal(tester, find.textContaining('Próxima recolha: '));
    expect(find.textContaining('Última recolha'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a failed collection is tinted in Mais and opens its status for admins',
    (tester) async {
      final fixture = InterfaceFixture(
        signedIn: true,
        admin: true,
        latestRun: runEnded(const Duration(hours: 2), 'failed'),
      );
      await _open(tester, fixture, location: AppRoutes.more);
      await _reveal(tester, find.text('A última recolha falhou'));
      expect(find.textContaining('Há 2 h · Próxima recolha: '), findsOneWidget);
      final context = tester.element(find.text('A última recolha falhou'));
      final scheme = Theme.of(context).colorScheme;
      final tile = collectionTile(tester, 'A última recolha falhou');
      expect(tile.tileColor, scheme.errorContainer);
      expect(tile.textColor, scheme.onErrorContainer);

      await tester.tap(find.text('A última recolha falhou'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Estado da recolha'), findsOneWidget);
      await _reveal(tester, find.text('Este mês'));
      expect(
        find.textContaining('1 recolha este mês, cerca de'),
        findsOneWidget,
      );
      await _reveal(tester, find.text('Qualidade dos dados'));
      expect(find.text('Ainda não há anúncios ativos.'), findsOneWidget);
      // The titles no model recognised, and adding one as a name (N.231).
      await _reveal(tester, find.text('Títulos não reconhecidos'));
      expect(find.text('«nc 75 x»'), findsOneWidget);
      expect(find.text('7 anúncios\nParece a Honda NC750X'), findsOneWidget);
      expect(
        find.text(
          '3 anúncios\nJá se escreve como Honda CB125R: outra regra '
          'deixou-o de fora',
        ),
        findsOneWidget,
      );
      expect(find.text('«pcx 125 abs»'), findsOneWidget);
      await tester.tap(find.text('«nc 75 x»'));
      await tester.pumpAndSettle();
      expect(find.text('Juntar a um modelo'), findsOneWidget);
      await tester.tap(find.text('Adicionar nome'));
      await tester.pumpAndSettle();
      expect(fixture.catalog.aliases['m-1'], ['nc 75']);
      expect(
        find.textContaining('Nome adicionado: a próxima recolha'),
        findsOneWidget,
      );
      // The app's own errors, and the whole of one to copy (N.234).
      await _reveal(tester, find.text('Erros da app'));
      expect(
        find.text('Null check operator used on a null value'),
        findsOneWidget,
      );
      expect(
        find.text('5 vezes · há 1 h\nweb Safari, versão 812 · /deals/:id'),
        findsOneWidget,
      );
      await tester.tap(find.text('Null check operator used on a null value'));
      await tester.pumpAndSettle();
      expect(find.text('Erro da app'), findsOneWidget);
      expect(
        find.text(
          '#0 ListingDetailPage.build (listing_detail_page.dart:120:7)',
        ),
        findsOneWidget,
      );
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      // The earlier "Nome adicionado" message would keep this one queued.
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
          .clearSnackBars();
      await tester.tap(find.text('Copiar'));
      await tester.pumpAndSettle();
      expect(copied, startsWith('Null check operator used on a null value\n'));
      expect(copied, contains('listing_detail_page.dart:120:7'));
      expect(find.text('Erro copiado.'), findsOneWidget);
      // The photo hints against the admins' marks (N.222).
      await _reveal(tester, find.text('Pistas nas fotos'));
      expect(
        find.text('Marcadas com problema: as pistas apanharam 6 de 8 (75 %)'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Possíveis peças em falta: 41 fotos; das marcadas, 1 com problema '
          'e 6 sem',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('distance without a home asks for the home first', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture);
    Future<void> chooseNearest() async {
      await _reveal(tester, find.byTooltip('Ordenar'));
      await tester.tap(find.byTooltip('Ordenar'));
      await tester.pumpAndSettle();
      expect(find.text('Indique primeiro a sua localidade'), findsOneWidget);
      await tester.tap(
        find.ancestor(
          of: find.text('Mais perto'),
          matching: find.byType(CheckedPopupMenuItem<ListingSort>),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Leaving the town search keeps the order.
    await chooseNearest();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppSheet),
            matching: find.byTooltip('Fechar'),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(fixture.listings.state.sort, isNot(ListingSort.nearest));

    // The distance filter is off and offers the same search.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ExpansionTile, 'Local e distância'));
    await tester.pumpAndSettle();
    expect(
      find.text('Indique a sua localidade para filtrar por distância'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(TextButton, 'Indicar a sua localidade'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    await tester.pumpAndSettle();

    // A town found and picked is saved, then the order applies.
    await chooseNearest();
    await tester.enterText(
      find.descendant(
        of: find.byType(AppSheet),
        matching: find.byType(TextField),
      ),
      'por',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Porto'));
    await tester.pumpAndSettle();
    expect(fixture.home.place?.name, 'Porto');
    expect(fixture.repository.lastSort, ListingSort.nearest);

    await tester.tap(find.byTooltip('Ordenar'));
    await tester.pumpAndSettle();
    expect(find.text('Indique primeiro a sua localidade'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter sections open on a tap and say what is chosen', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(tester, fixture);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Filtros'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilterChip, 'MT-07'), findsNothing);

    await tester.tap(find.widgetWithText(ExpansionTile, 'Modelos'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'MT-07'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ExpansionTile).first,
        matching: find.text('MT-07'),
      ),
      findsWidgets,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    await tester.pumpAndSettle();
    expect(fixture.listings.state.filters.motorcycleIds, ['mt07']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings stay navigable with large text on a small phone', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.more,
      size: const Size(320, 720),
      textScale: 2,
    );
    expect(find.text('A sua garagem'), findsOneWidget);
    // The collection's line comes first (UI.6), then the sections.
    await tester.scrollUntilVisible(
      find.textContaining('Próxima recolha: '),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.text('Modelos acompanhados'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Modelos acompanhados'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop rail and results accommodate enlarged text', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      size: const Size(1440, 1000),
      textScale: 2,
    );
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isFalse,
    );
    expect(find.byType(SliverGrid), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 720), const Size(1440, 1000)]) {
    testWidgets('listing detail and section tabs fit $size', (tester) async {
      await _open(
        tester,
        InterfaceFixture(),
        size: size,
        location: AppRoutes.listingDetail(interfaceListing(0).id),
      );
      final photo = tester.getRect(find.byType(PhotoGallery));
      // The bar below: the price and where it sits against the market,
      // not the bike's name nor the Deal Score (N.175).
      final bottomBar = find.byType(ListingBottomBar);
      expect(
        find.descendant(
          of: bottomBar,
          matching: find.text('11,4 % abaixo da mediana'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bottomBar, matching: find.text('Yamaha MT-07')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: bottomBar,
          matching: find.textContaining('DEAL SCORE'),
        ),
        findsNothing,
      );
      final headline = tester.getRect(
        find
            .descendant(
              of: find.byType(ListingHeader),
              matching: find.text('Yamaha MT-07'),
            )
            .first,
      );
      if (size.width >= 840) {
        expect(headline.left, greaterThan(photo.right));
      } else {
        expect(headline.top, greaterThan(photo.bottom));
      }
      expect(find.text('Ver no Standvirtual'), findsOneWidget);
      // Stitch's ad page (UI.2): the site and the ad's age on the photo,
      // the specs as chips, the price against the median, both scores.
      expect(find.text('STANDVIRTUAL'), findsOneWidget);
      expect(find.text('690 cc'), findsOneWidget);
      expect(find.text('Particular'), findsOneWidget);
      expect(find.textContaining('abaixo da mediana ('), findsOneWidget);
      expect(find.textContaining('Mediana nacional (2023, '), findsOneWidget);
      expect(find.text('DEAL SCORE'), findsOneWidget);
      expect(find.text('RISK SCORE'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(TabBar),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final tabs = tester.widget<TabBar>(find.byType(TabBar));
      expect(tabs.tabs.cast<Tab>().map((tab) => tab.text), [
        'Avaliação',
        'Detalhes',
        'Mercado',
        'Negociar',
      ]);
      // The tab itself in reach, not just the bar's top edge: drag the
      // ad's own list until the tap would land on it.
      await tester.dragUntilVisible(
        find.text('Detalhes'),
        find
            .ancestor(
              of: find.byType(TabBar),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detalhes'));
      await tester.pumpAndSettle();
      expect(find.text('A mota'), findsOneWidget);
      await tester.tap(find.text('Avaliação'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 720), 2.0),
  ]) {
    testWidgets('Negociar\'s tools are a line each that opens a sheet '
        '(N.216), ${size.width} wide, text x$scale', (tester) async {
      await _open(
        tester,
        InterfaceFixture(),
        size: size,
        textScale: scale,
        location: AppRoutes.listingDetail(interfaceListing(0).id),
      );
      await _reveal(tester, find.byType(TabBar));
      await tester.dragUntilVisible(
        find.text('Negociar'),
        find
            .ancestor(
              of: find.byType(TabBar),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Negociar'));
      await tester.pumpAndSettle();

      await _reveal(tester, find.text('Preparar a compra'));
      final message = find.text('Mensagem para o vendedor');
      await _reveal(tester, message);
      // The message itself waits for the sheet.
      expect(find.widgetWithText(FilledButton, 'Copiar'), findsNothing);
      await tester.tap(message);
      await tester.pumpAndSettle();
      expect(find.byType(AppSheet), findsOneWidget);
      // Copying and Gemini's version pinned at the bottom (N.226).
      expect(find.widgetWithText(FilledButton, 'Copiar'), findsOneWidget);
      expect(
        find.widgetWithText(TextButton, 'Escrever com IA'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      final financing = find.text('E se pagar a prestações?');
      await _reveal(tester, financing);
      expect(find.text('TAEG'), findsNothing);
      await tester.tap(financing);
      await tester.pumpAndSettle();
      expect(find.text('TAEG'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
      expect(find.byType(AppSheet), findsNothing);
    });
  }

  testWidgets('switching detail tabs preserves an expanded description', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    await _reveal(tester, find.byType(TabBar));
    await tester.tap(find.text('Detalhes'));
    await tester.pumpAndSettle();
    await _reveal(tester, find.text('Mostrar tudo'));
    await tester.tap(find.text('Mostrar tudo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(TabBar),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    // Clear of the bar, which the page now runs under (N.179).
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Detalhes'));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar menos'), findsOneWidget);
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
  });

  testWidgets('on a phone the bar collapses over the photo (N.179)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    AppBar bar() => tester.widget<AppBar>(
      find.descendant(
        of: find.byType(ListingDetailPage),
        matching: find.byType(AppBar),
      ),
    );
    expect(find.byType(SliverAppBar), findsOneWidget);
    // Edge to edge from the top of the screen, light buttons on it.
    final photo = tester.getRect(find.byType(PhotoGallery));
    expect(photo.top, 0);
    expect(photo.left, 0);
    expect(photo.width, 390);
    expect(bar().foregroundColor, AppColors.onPhoto);
    // A black status bar running on into the photo's shade.
    expect(bar().systemOverlayStyle?.statusBarColor, AppColors.photoBackdrop);
    final back = tester.getRect(find.byType(BackButton));
    expect(photo.contains(back.center), isTrue);
    expect(find.byTooltip('Partilhar o anúncio'), findsOneWidget);
    // A swipe turns the photo and a tap enlarges it: no round buttons.
    expect(find.byTooltip('Ampliar fotografias'), findsNothing);
    expect(find.byTooltip('Foto seguinte'), findsNothing);
    // The heading and the tabs keep the page's margins.
    final heading = tester.getRect(
      find
          .descendant(
            of: find.byType(ListingHeader),
            matching: find.text('Yamaha MT-07'),
          )
          .first,
    );
    expect(heading.left, greaterThanOrEqualTo(20));
    expect(heading.top, greaterThan(photo.bottom));

    // Past the photo the bar is the usual one, pinned at the top.
    await tester.drag(
      find.byType(Scrollable).first,
      Offset(0, -(photo.bottom + 40)),
    );
    await tester.pumpAndSettle();
    expect(bar().foregroundColor, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('beside the summary on a computer, under a solid bar', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      size: const Size(1440, 1000),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    final bar = find.descendant(
      of: find.byType(ListingDetailPage),
      matching: find.byType(AppBar),
    );
    expect(tester.widget<AppBar>(bar).backgroundColor, isNull);
    expect(
      tester.getRect(find.byType(PhotoGallery)).top,
      greaterThanOrEqualTo(tester.getRect(bar).bottom),
    );
  });

  testWidgets('the bar names the bike once its heading scrolls away (F.4)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    final bar = find.descendant(
      of: find.byType(ListingDetailPage),
      matching: find.byType(AppBar),
    );
    // No title of its own while the heading shows (N.175); on a phone
    // the photo's tags are in the bar too, in its collapsing background.
    final plain = find.descendant(
      of: find.descendant(of: bar, matching: find.byType(NavigationToolbar)),
      matching: find.byType(Text),
    );
    final compact = find.descendant(
      of: bar,
      matching: find.text('Yamaha MT-07\n2023'),
    );
    final list = find.byType(Scrollable).first;
    // Negociar is long enough to scroll the heading well away.
    await _reveal(tester, find.byType(TabBar));
    await tester.tap(find.text('Negociar'));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(plain, findsNothing);
    expect(compact, findsNothing);

    // The ad's own scroll view (the thumbnails' strip is a list too).
    final page = list;
    final heading = find
        .descendant(of: page, matching: find.text('Yamaha MT-07'))
        .first;
    final past = tester.getBottomLeft(heading).dy - tester.getTopLeft(page).dy;
    final position = tester.state<ScrollableState>(list).position;
    expect(
      position.maxScrollExtent,
      greaterThan(past + 40),
      reason: 'the page must scroll past its heading',
    );

    // Just past the heading (the drag loses its touch slop first).
    await tester.drag(list, Offset(0, -(past + 40)));
    await tester.pumpAndSettle();
    expect(compact, findsOneWidget);

    // A long jump lets go of the heading's item: still named.
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(compact, findsOneWidget);

    await tester.drag(list, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(plain, findsNothing);
    expect(compact, findsNothing);

    // The page remembers the part: leave it on Avaliação.
    await _reveal(tester, find.byType(TabBar));
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sharing an ad copies its link where there is no share sheet', (
    tester,
  ) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final listing = interfaceListing(0);
    await _open(
      tester,
      InterfaceFixture(),
      size: const Size(320, 720),
      textScale: 2,
      location: AppRoutes.listingDetail(listing.id),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Partilhar o anúncio'));
    await tester.pumpAndSettle();
    expect(copied, startsWith('Yamaha MT-07 · 2023 · '));
    expect(copied, contains('Anúncio original: ${listing.url}'));
    expect(copied, endsWith('/#${AppRoutes.listingDetail(listing.id)}'));
    expect(find.text('Link copiado. Cole-o numa mensagem.'), findsOneWidget);
  });

  testWidgets('the ad compares through a labelled button (N.175)', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    await _open(
      tester,
      fixture,
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    final bar = find.descendant(
      of: find.byType(ListingDetailPage),
      matching: find.byType(AppBar),
    );
    expect(
      find.descendant(of: bar, matching: find.byIcon(Icons.compare_arrows)),
      findsNothing,
    );
    // The summary's, above the cards of the same bike elsewhere.
    final compare = find.text('Comparar').first;
    await _reveal(tester, compare);
    await tester.tap(compare);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, [interfaceListing(0).id]);
    final remove = find.text('Retirar da comparação').first;
    expect(remove, findsOneWidget);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(fixture.compare.state, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an ad opened from a list opens on the part last read (F.4)', (
    tester,
  ) async {
    final router = await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    int section() =>
        DefaultTabController.of(tester.element(find.byType(TabBar))).index;
    await _reveal(tester, find.byType(TabBar));
    expect(section(), 0);
    await tester.tap(find.text('Negociar'));
    await tester.pumpAndSettle();
    expect(section(), 3);

    router.go(AppRoutes.deals);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListingCard).first);
    await tester.pumpAndSettle();
    await _reveal(tester, find.byType(TabBar));
    expect(section(), 3, reason: 'went on from Ofertas');

    // A notification, an alert or a shared link: the ad from the start.
    router.go(AppRoutes.listingDetail(interfaceListing(2).id));
    await tester.pumpAndSettle();
    await _reveal(tester, find.byType(TabBar));
    expect(section(), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ofertas\' bar opens "Avaliar um anúncio" (N.195)', (
    tester,
  ) async {
    final router = await _open(tester, InterfaceFixture(firstMinute: true));
    final entry = find.descendant(
      of: find.byType(AppBar),
      matching: find.widgetWithText(TextButton, 'Avaliar anúncio'),
    );
    expect(entry, findsOneWidget);
    // Beside the newcomer's questions, not instead of them.
    expect(find.byType(FirstMinuteCard), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.checkAd);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow bar keeps the ad check as an icon (N.195)', (
    tester,
  ) async {
    await _open(tester, InterfaceFixture(), size: const Size(320, 720));
    expect(find.text('Avaliar anúncio'), findsNothing);
    expect(find.byTooltip('Avaliar um anúncio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a checked ad opens with its report, once (N.195)', (
    tester,
  ) async {
    final router = await _open(tester, InterfaceFixture());
    router.go(AppRoutes.checkAd);
    await tester.pumpAndSettle();
    unawaited(
      router.push(
        AppRoutes.listingDetail(interfaceListing(0).id),
        extra: AppRoutes.fromCheckAd,
      ),
    );
    await tester.pumpAndSettle();
    // Negociar is built only when opened: the report is on Avaliação.
    await _reveal(tester, find.byType(TabBar));
    final report = find.byType(ListingReportCard, skipOffstage: false);
    expect(report, findsOneWidget);
    expect(find.byType(CheckAnotherAdCard), findsNothing);
    await tester.tap(find.text('Negociar'));
    await tester.pumpAndSettle();
    expect(report, findsOneWidget, reason: 'not built twice');
    // The part last read outlives the page: leave it on Avaliação.
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a shared ad offers a visitor to check another (N.195)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    final another = find.byType(CheckAnotherAdCard);
    await _reveal(tester, another);
    await tester.tap(
      find.descendant(of: another, matching: find.text('Avaliar um anúncio')),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.checkAd), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a signed-in account is not offered another ad check (N.195)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(signedIn: true),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    await _reveal(tester, find.byType(MoreToCheckCard));
    expect(find.byType(CheckAnotherAdCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buying abroad is one line that opens a sheet (F.4, N.218)', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    await _reveal(tester, find.byType(TabBar));
    await tester.tap(find.text('Mercado'));
    await tester.pumpAndSettle();
    final title = find.text('E se a comprar no estrangeiro?');
    await _reveal(tester, title);
    expect(
      find.text(
        'Some o ISV, a legalização e o transporte a um preço de Espanha, '
        'França ou Alemanha.',
      ),
      findsOneWidget,
    );
    expect(find.text('Preço lá'), findsNothing);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsOneWidget);
    expect(find.text('Preço lá'), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byType(AppSheet))).pop();
    await tester.pumpAndSettle();
    // The part last read outlives the page: leave Avaliação for the tests
    // that open ads from Ofertas.
    await tester.scrollUntilVisible(
      find.byType(TabBar),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
  });

  testWidgets('a tap on the price chart paints its whole bubble (N.132)', (
    tester,
  ) async {
    final fixture = InterfaceFixture();
    final now = DateTime.now();
    fixture.repository.priceHistory = [
      PricePoint(
        price: 8500,
        observedAt: now.subtract(const Duration(days: 15)),
      ),
      PricePoint(
        price: 8000,
        observedAt: now.subtract(const Duration(days: 10)),
      ),
      PricePoint(price: 1, observedAt: now.subtract(const Duration(days: 5))),
      PricePoint(
        price: 7700,
        observedAt: now.subtract(const Duration(days: 4)),
      ),
    ];
    await _open(
      tester,
      fixture,
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    await _reveal(tester, find.byType(TabBar));
    await tester.tap(find.text('Mercado'));
    await tester.pumpAndSettle();
    await _reveal(tester, find.text('Toque no gráfico para ver cada preço'));
    expect(tester.takeException(), isNull);
    final chart = find.descendant(
      of: find.byType(ThisPriceCard),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.size.height == 200,
      ),
    );
    expect(chart, findsOneWidget);
    // Each point in turn: the bubble has two lines (the price, then the
    // date and the move), and reading a freed line's height threw in the
    // middle of the paint, which left the rest of the page blank.
    await Scrollable.ensureVisible(tester.element(chart), alignment: 0.5);
    await tester.pumpAndSettle();
    final box = tester.getRect(chart);
    for (final x in [0.05, 0.35, 0.65, 0.95]) {
      final at = Offset(box.left + box.width * x, box.center.dy);
      expect(
        tester
            .hitTestOnBinding(at)
            .path
            .any((entry) => entry.target == tester.renderObject(chart)),
        isTrue,
      );
      await tester.tapAt(at);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Toque no gráfico para ver cada preço'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(TabBar),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    // Clear of the bar pinned at the top (N.179).
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avaliação'));
    await tester.pumpAndSettle();
  });

  testWidgets('the detail verdict remains readable with enlarged text', (
    tester,
  ) async {
    await _open(
      tester,
      InterfaceFixture(),
      size: const Size(320, 720),
      textScale: 2,
      location: AppRoutes.listingDetail(interfaceListing(0).id),
    );
    await _reveal(tester, find.text('10/100'));
    expect(tester.takeException(), isNull);
    expect(find.text('10/100'), findsOneWidget);
  });

  for (final score in [9, 92, 100]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'the score $score is centred in its badge at ${scale}x text',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              locale: AppLanguage.portuguese.locale,
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: appLocales,
              theme: AppTheme.light,
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [DealScoreBadge(score: score)],
                    ),
                  ),
                ),
              ),
            ),
          );
          final badge = tester.getRect(find.byType(DealScoreBadge));
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text('$score'),
          );
          final painter =
              TextPainter(
                text: paragraph.text,
                textAlign: paragraph.textAlign,
                textDirection: paragraph.textDirection,
                textScaler: TextScaler.linear(scale),
              )..layout(
                minWidth: paragraph.size.width,
                maxWidth: paragraph.size.width,
              );
          addTearDown(painter.dispose);
          final line = painter.computeLineMetrics().single;
          final center = paragraph.localToGlobal(
            Offset(
              line.left + line.width / 2,
              line.baseline - line.ascent + line.height / 2,
            ),
          );

          expect(center.dx, closeTo(badge.center.dx, 0.5));
          expect(center.dy, closeTo(badge.center.dy, 0.5));
        },
      );
    }
  }

  testWidgets('fullscreen affordance opens the photo currently selected', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final listingId = interfaceListing(0).id;
    const images = [
      'https://example.test/one.jpg',
      'https://example.test/two.jpg',
    ];
    PhotoViewerArgs? received;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: PhotoGallery(listingId: listingId, images: images),
          ),
        ),
        GoRoute(
          path: AppRoutes.listingPhotos(listingId),
          builder: (_, state) {
            received = PhotoViewerArgs.fromExtra(state.extra);
            return const Scaffold(body: Text('Fotografias'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(interfaceApp(router));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Foto seguinte'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Ampliar fotografias'));
    await tester.pumpAndSettle();
    expect(received?.index, 1);
    expect(received?.images, images);
    expect(find.text('Fotografias'), findsOneWidget);
  });

  testWidgets('the thumbnail strip keeps the photo shown in view', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final images = [
      for (var i = 1; i <= 12; i++) 'https://example.test/$i.jpg',
    ];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: PhotoGallery(listingId: 'l1', images: images),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(interfaceApp(router));
    await tester.pumpAndSettle();
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byTooltip('Foto seguinte'));
      await tester.pumpAndSettle();
    }
    expect(find.text('10 / 12'), findsOneWidget);
    final thumb = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == '10 / 12' &&
          widget.properties.selected == true,
    );
    expect(thumb, findsOneWidget);
    final strip = tester.getRect(find.byType(ListView));
    final shown = tester.getRect(thumb);
    expect(shown.left, greaterThanOrEqualTo(strip.left));
    expect(shown.right, lessThanOrEqualTo(strip.right));
  });

  testWidgets('a few thumbnails sit centred under the photo (N.133)', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final images = [for (var i = 1; i <= 4; i++) 'https://example.test/$i.jpg'];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: PhotoGallery(listingId: 'l1', images: images),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(interfaceApp(router));
    await tester.pumpAndSettle();
    Rect thumb(int i) => tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == '$i / 4',
      ),
    );
    final photo = tester.getRect(find.byType(PhotoGallery));
    expect(
      (thumb(1).left + thumb(4).right) / 2,
      moreOrLessEquals(photo.center.dx, epsilon: 0.5),
    );
    expect(thumb(1).left, greaterThan(photo.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty states scroll instead of overflowing large text', (
    tester,
  ) async {
    _screen(tester, const Size(320, 240));
    var acted = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: StateMessage(
            icon: Icons.search_off,
            title: 'Ainda não há anúncios',
            message: 'Escolha os modelos que quer acompanhar.',
            actionLabel: 'Escolher modelos',
            onAction: () => acted = true,
          ),
        ),
      ),
    );
    final action = find.text('Escolher modelos');
    await _reveal(tester, action);
    await tester.tap(action);
    expect(acted, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('section headings can wrap without a fixed-height clip', (
    tester,
  ) async {
    _screen(tester, const Size(320, 720));
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.portuguese.locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appLocales,
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: ListView(
              children: const [
                SectionCard(
                  title: 'Comparação com uma mota nova',
                  children: [Text('Uma referência para a sua decisão.')],
                ),
                DealScoreBadge(score: 100),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // N.162: the guides, in both languages, on a narrow enlarged screen.
  for (final language in AppLanguage.values) {
    testWidgets('maintenance guides fit a narrow enlarged screen ($language)', (
      tester,
    ) async {
      _screen(tester, const Size(320, 720));
      for (final location in [
        AppRoutes.maintenanceGuides(bike: 'Yamaha MT-07'),
        for (final guide in MaintenanceGuide.values)
          AppRoutes.maintenanceGuide(guide.name, bike: 'Yamaha MT-07'),
      ]) {
        // With the bike's manual figures (N.163), the longest of them.
        const sheet = BikeCareSheet(
          oilGrade: 'SAE 10W-40, API SG, JASO MA',
          oilLitres: 2.3,
          oilFilterLitres: 2.6,
          sparkPlug: 'NGK LMAR8A-9',
          tyreFrontKpa: 225,
          tyreRearKpa: 250,
          chainSlackMinMm: 51,
          chainSlackMaxMm: 56,
          coolantLitres: 1.6,
          coolantYears: 3,
          brakeFluid: 'DOT 4',
          brakeFluidYears: 2,
          battery: 'YTZ10S',
          manualUrl: 'https://library.ymcapps.net/library/om/a_06.pdf',
        );
        final router = GoRouter(
          initialLocation: location,
          routes: [
            GoRoute(
              path: AppRoutes.maintenanceGuidesPath,
              builder: (_, state) => MaintenanceGuidesPage(
                bike: state.uri.queryParameters['bike'],
              ),
            ),
            GoRoute(
              path: AppRoutes.maintenanceGuidePath,
              builder: (_, state) => MaintenanceGuidePage(
                guide: guideNamed(state.uri.queryParameters['guide'])!,
                bike: state.uri.queryParameters['bike'],
                sheet: sheet,
                // A chosen video (N.164), its title long, for the oil.
                videos: const [
                  GuideVideo(
                    guide: 'oil',
                    language: 'pt',
                    videoId: 'aaaaaaaaaaa',
                    title:
                        'Yamaha MT-07: como mudar o óleo e o filtro em casa, '
                        'passo a passo, com todas as ferramentas necessárias',
                    channel: 'Uma garagem com um nome bastante comprido',
                    durationSeconds: 3725,
                  ),
                ],
              ),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          MaterialApp.router(
            locale: language.locale,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: appLocales,
            theme: AppTheme.light,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final withVideo = location.contains('guide=oil');
        final guidePage = location.startsWith(AppRoutes.maintenanceGuidePath);
        final end = guidePage
            // Every guide ends with "Onde comprar" (N.202), a line of
            // "Mais ajuda" since N.220.
            ? find.text(language.messages.guideShops)
            : find.text(
                guideText(MaintenanceGuide.valves, language: language).title,
              );
        if (withVideo) {
          final more = find.text(language.messages.guideMoreVideos);
          await _reveal(tester, more);
          expect(more, findsOneWidget, reason: location);
        }
        await _reveal(tester, end);
        expect(end, findsOneWidget, reason: location);
        expect(tester.takeException(), isNull, reason: location);
        // The YouTube search is a line only when no video was chosen.
        if (guidePage) {
          expect(
            find.text(language.messages.guideWatchVideos),
            withVideo ? findsNothing : findsOneWidget,
            reason: location,
          );
        }
        if (guidePage) {
          // The shops and their note open in a sheet, and fit it.
          await tester.ensureVisible(end);
          await tester.pumpAndSettle();
          await tester.tap(end);
          await tester.pumpAndSettle();
          final note = find.text(language.messages.guideShopsNote);
          await tester.ensureVisible(note);
          await tester.pumpAndSettle();
          expect(note, findsOneWidget, reason: location);
          expect(tester.takeException(), isNull, reason: location);
          Navigator.of(tester.element(find.byType(AppSheet))).pop();
          await tester.pumpAndSettle();
        }
      }
    });
  }
}

/// A text that starts with [prefix] ("2023 · 12 000 km").
Finder _textStarting(String prefix) => find.byWidgetPredicate(
  (widget) => widget is Text && (widget.data?.startsWith(prefix) ?? false),
);
