import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/widgets/app_sheet.dart';
import 'package:motorcycle_deal_tracker/core/widgets/searchable_picker.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/site_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/catalog_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/widgets/add_model_sheet.dart';

import '../integration_test/support/interface_fixture.dart';

import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';

class _Catalog extends Fake implements CatalogRepository {
  List<SiteMake> makes = const [SiteMake(id: 'honda', name: 'Honda', ads: 32)];
  bool failMakes = false;
  bool failModels = false;
  Completer<List<SiteMake>>? pendingMakes;

  @override
  Future<List<SiteMake>> getSiteMakes() async {
    if (failMakes) throw StateError('unavailable');
    if (pendingMakes case final pending?) return await pending.future;
    return makes;
  }

  @override
  Future<List<SiteModel>> getSiteModels(String makeId) async {
    if (failModels) throw StateError('unavailable');
    return const [
      SiteModel(
        source: 'standvirtual',
        makeId: 'honda',
        id: 'forza',
        name: 'Forza',
        ads: 32,
      ),
    ];
  }
}

void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> open(
    WidgetTester tester,
    _Catalog repository,
    ValueChanged<NewModel?> onResult, {
    double textScale = 1,
    bool forValue = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await showAddModelSheet(
                  context,
                  repository,
                  forValue: forValue,
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> enter(WidgetTester tester, String label, String value) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, value);
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Adicionar');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> pickBrand(WidgetTester tester) async {
    await tester.tap(find.byType(SearchablePickerField<SiteMake>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Honda').last);
    await tester.pumpAndSettle();
  }

  testWidgets('a picked model includes both sources without exposing URLs', (
    tester,
  ) async {
    NewModel? result;
    await open(tester, _Catalog(), (value) => result = value);
    await pickBrand(tester);
    await tester.tap(find.byType(SearchablePickerField<SiteModel>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forza').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('OLX e no Standvirtual'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.textContaining('só o Standvirtual'), findsNothing);
    expect(find.textContaining('32 anúncios'), findsNothing);
    await enter(tester, 'Cilindrada (opcional)', '350');
    await enter(tester, 'Desde o ano', '2022');
    await submit(tester);

    expect(result?.brand, 'Honda');
    expect(result?.model, 'Forza 350');
    expect(result?.engineCcMin, 315);
    expect(result?.engineCcMax, 385);
    expect(
      result?.standvirtualSearch,
      'https://www.standvirtual.com/motos/honda/forza/q-350',
    );
    expect(result?.minYear, 2022);
  });

  // N.171: a site's model can be a family; the person names their version
  // and the site's searches stay.
  testWidgets('the picked name can be corrected', (tester) async {
    NewModel? result;
    await open(tester, _Catalog(), (value) => result = value);
    await pickBrand(tester);
    await tester.tap(find.byType(SearchablePickerField<SiteModel>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forza').last);
    await tester.pumpAndSettle();

    await enter(tester, 'Cilindrada (opcional)', '350');
    final name = find.widgetWithText(TextField, 'Nome do modelo');
    expect(tester.widget<TextField>(name).controller?.text, 'Forza 350');
    await enter(tester, 'Nome do modelo', 'Forza 350 Sport');
    await enter(tester, 'Cilindrada (opcional)', '300');
    expect(
      tester.widget<TextField>(name).controller?.text,
      'Forza 350 Sport',
      reason: 'a typed name stays',
    );
    await submit(tester);

    expect(result?.model, 'Forza 350 Sport');
    expect(
      result?.standvirtualSearch,
      'https://www.standvirtual.com/motos/honda/forza/q-300',
    );
  });

  testWidgets('the open list has a search box that narrows it', (tester) async {
    await open(
      tester,
      _Catalog()
        ..makes = const [
          SiteMake(id: 'yamaha', name: 'Yamaha', ads: 400),
          SiteMake(id: 'bmw', name: 'BMW', ads: 549),
          SiteMake(id: 'honda', name: 'Honda', ads: 32),
        ],
      (_) {},
    );
    await tester.tap(find.byType(SearchablePickerField<SiteMake>));
    await tester.pumpAndSettle();

    // The list opens over the add-model sheet (N.226: both are AppSheets).
    final dialog = find.byType(AppSheet).last;
    final names = find.descendant(of: dialog, matching: find.byType(ListTile));
    expect(
      [
        for (final tile in tester.widgetList<ListTile>(names))
          (tile.title! as Text).data,
      ],
      ['BMW', 'Honda', 'Yamaha'],
    );
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'ya',
    );
    await tester.pump();
    expect(names, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('Yamaha')),
      findsOneWidget,
    );

    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'ducati',
    );
    await tester.pump();
    expect(find.text('Nada encontrado'), findsOneWidget);
  });

  testWidgets('manual names need no copied addresses or aliases', (
    tester,
  ) async {
    NewModel? result;
    await open(tester, _Catalog()..makes = [], (value) => result = value);

    expect(find.text('Pesquisa no OLX'), findsNothing);
    expect(find.textContaining('Pesquisa no Standvirtual'), findsNothing);
    await enter(tester, 'Marca', ' Honda ');
    await enter(tester, 'Modelo', 'ADV');
    await enter(tester, 'Cilindrada (opcional)', '350');
    await enter(tester, 'Desde o ano', '2024');
    await submit(tester);

    expect(result?.brand, 'Honda');
    expect(result?.model, 'ADV 350');
    expect(result?.engineCcMin, 315);
    expect(result?.engineCcMax, 385);
    expect(result?.olxSearch, isNull);
    expect(result?.standvirtualSearch, isNull);
    expect(result?.aliases, isEmpty);
  });

  testWidgets('catalog failures are visible and manual entry still works', (
    tester,
  ) async {
    NewModel? result;
    await open(tester, _Catalog()..failMakes = true, (value) => result = value);

    expect(
      find.textContaining('Não foi possível carregar as marcas'),
      findsOneWidget,
    );
    await enter(tester, 'Marca', 'Norton');
    await enter(tester, 'Modelo', 'V4 SV');
    await submit(tester);
    expect(result?.model, 'V4 SV');
  });

  testWidgets('a model-list failure keeps the chosen brand for manual entry', (
    tester,
  ) async {
    NewModel? result;
    await open(
      tester,
      _Catalog()..failModels = true,
      (value) => result = value,
    );
    await pickBrand(tester);

    expect(
      find.textContaining('Não foi possível carregar os modelos'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Escrever à mão'));
    await tester.pump();
    await tester.tap(find.text('Escrever à mão'));
    await tester.pumpAndSettle();
    await enter(tester, 'Modelo', 'CB500F');
    await submit(tester);
    expect(result?.brand, 'Honda');
    expect(result?.model, 'CB500F');
  });

  testWidgets('suggestions never block manual entry while loading', (
    tester,
  ) async {
    final makes = Completer<List<SiteMake>>();
    NewModel? result;
    await open(
      tester,
      _Catalog()..pendingMakes = makes,
      (value) => result = value,
    );

    await tester.tap(find.text('Escrever à mão'));
    await tester.pumpAndSettle();
    await enter(tester, 'Marca', 'Norton');
    await enter(tester, 'Modelo', 'Atlas');
    await submit(tester);
    makes.complete([]);
    await tester.pump();
    expect(result?.model, 'Atlas');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the compact form supports enlarged text and optional aliases', (
    tester,
  ) async {
    NewModel? result;
    await open(
      tester,
      _Catalog()..makes = [],
      (value) => result = value,
      textScale: 2,
    );
    await enter(tester, 'Marca', 'Kawasaki');
    await enter(tester, 'Modelo', 'Z650');
    await tester.ensureVisible(find.text('Outros nomes do modelo'));
    await tester.pump();
    await tester.tap(find.text('Outros nomes do modelo'));
    await tester.pumpAndSettle();
    await enter(tester, 'Outros nomes (opcional)', 'Z 650, Z-650');
    await submit(tester);

    expect(result?.aliases, ['Z 650', 'Z-650']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('for a bike\'s value: no first year or other names', (
    tester,
  ) async {
    NewModel? result;
    await open(
      tester,
      _Catalog()..makes = [],
      (value) => result = value,
      forValue: true,
    );

    expect(find.text('Que mota tem?'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Desde o ano'), findsNothing);
    expect(find.text('Outros nomes do modelo'), findsNothing);
    await enter(tester, 'Marca', 'Kawasaki');
    await enter(tester, 'Modelo', 'Z650');
    final button = find.widgetWithText(FilledButton, 'Usar este modelo');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(result?.brand, 'Kawasaki');
    expect(result?.model, 'Z650');
  });
}
