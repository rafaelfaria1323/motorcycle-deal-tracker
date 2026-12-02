import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/widgets/owned_bike_form.dart';

import '../integration_test/support/interface_fixture.dart';

// "A minha mota" with any model (N.120): besides the followed models, the
// form offers "Outra marca ou modelo…", and the model picked there is the
// bike's.
void main() {
  setUpAll(loadInterfaceFonts);

  Future<void> open(
    WidgetTester tester, {
    required List<OwnedBikeModel> models,
    required Future<OwnedBikeModel?> Function() pickOther,
    required ValueChanged<OwnedBikeDraft?> onResult,
    OwnedBikeDraft? initial,
    OwnedBikeModel? model,
    Map<String, int> eClutchFrom = const {},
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
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await showOwnedBikeForm(
                  context,
                  initial: initial,
                  model: model,
                  models: models,
                  pickOther: pickOther,
                  eClutchFrom: eClutchFrom,
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> chooseOther(WidgetTester tester) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outra marca ou modelo…').last);
    await tester.pumpAndSettle();
  }

  testWidgets('a model nobody follows is picked and saved', (tester) async {
    OwnedBikeDraft? saved;
    var asked = 0;
    await open(
      tester,
      models: const [],
      pickOther: () async {
        asked++;
        return (id: 'versys', name: 'Kawasaki Versys 650');
      },
      onResult: (bike) => saved = bike,
    );

    await chooseOther(tester);
    expect(asked, 1);
    expect(find.text('Kawasaki Versys 650'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Ano'), '2019');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved?.motorcycleId, 'versys');
    expect(saved?.year, 2019);
  });

  testWidgets('a cancelled pick keeps the model chosen before', (tester) async {
    OwnedBikeDraft? saved;
    await open(
      tester,
      models: const [(id: 'mt07', name: 'Yamaha MT-07')],
      pickOther: () async => null,
      onResult: (bike) => saved = bike,
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yamaha MT-07').last);
    await tester.pumpAndSettle();
    await chooseOther(tester);
    expect(find.text('Yamaha MT-07'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Ano'), '2021');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved?.motorcycleId, 'mt07');
  });

  // N.168: the switch only for a model and year with Honda's E-Clutch,
  // every year from the first; an ad's E-Clutch comes in switched on.
  testWidgets('the E-Clutch switch follows the model year', (tester) async {
    OwnedBikeDraft? saved;
    await open(
      tester,
      models: const [],
      pickOther: () async => null,
      model: (id: 'cb650r', name: 'Honda CB650R'),
      eClutchFrom: const {'cb650r': 2024},
      initial: OwnedBikeDraft(
        motorcycleId: 'cb650r',
        year: 2026,
        boughtOn: DateTime(2026, 11, 30),
        eClutch: true,
      ),
      onResult: (bike) => saved = bike,
    );
    expect(find.text('Com E-Clutch'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Ano'), '2023');
    await tester.pump();
    expect(find.text('Com E-Clutch'), findsNothing);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved?.eClutch, isFalse);
  });

  testWidgets('switched on for a later year', (tester) async {
    OwnedBikeDraft? saved;
    await open(
      tester,
      models: const [],
      pickOther: () async => null,
      model: (id: 'cb650r', name: 'Honda CB650R'),
      eClutchFrom: const {'cb650r': 2024},
      onResult: (bike) => saved = bike,
    );
    expect(find.text('Com E-Clutch'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Ano'), '2027');
    await tester.pump();
    await tester.tap(find.text('Com E-Clutch'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved?.eClutch, isTrue);
    expect(saved?.year, 2027);
  });
}
