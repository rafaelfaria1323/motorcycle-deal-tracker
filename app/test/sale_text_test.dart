import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/bike_value.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/maintenance_kind.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/sale_month.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/sale_text.dart';

OwnedBike _bike({
  bool eClutch = false,
  List<ServiceRecord> services = const [],
}) => OwnedBike(
  id: 'b1',
  purchase: OwnedBikeDraft(
    motorcycleId: 'cb650r',
    year: 2021,
    boughtOn: DateTime(2023, 4, 1),
    eClutch: eClutch,
  ),
  brand: 'Honda',
  model: 'CB650R',
  services: services,
);

ServiceRecord _done(
  String id,
  MaintenanceKind job,
  DateTime on, {
  int? km,
  String? workshop,
}) => (
  id: id,
  done: ServiceDraft(
    job: job,
    doneOn: on,
    km: km,
    cost: 180,
    workshop: workshop,
    note: 'Ligue 912 000 000',
  ),
);

/// Two services and new tyres, logged in no particular order.
final _log = [
  _done('s1', .service, DateTime(2024, 3, 12), km: 14500, workshop: 'Moto Sul'),
  _done('t1', .tyres, DateTime(2023, 5, 2)),
  _done('s0', .service, DateTime(2023, 4, 20), km: 9000),
];

SaleMonth _month(int month, int ads, int sold) => SaleMonth(
  month: month,
  ads: ads,
  soldWithin30: sold,
  soldPct: ads == 0 ? null : 100 * sold / ads,
);

String _price(double value) => Formatters.price(value);

void main() {
  group('salePrices', () {
    test('asks above the value and keeps the cheaper quarter as the floor', () {
      final prices = salePrices(
        const BikeValue(
          comparableCount: 12,
          estimate: 7000,
          low: 6420,
          high: 7600,
        ),
        null,
      )!;
      expect(prices.value, 7000);
      expect(prices.asking, 7350, reason: '5 % above, rounded down to 50 €');
      expect(prices.floor, 6400, reason: 'rounded down to 50 €');
      expect(prices.floorIsTradeIn, isFalse);
      expect(
        saleFloorLine(prices),
        'Não aceite menos de ${_price(6400)}: um quarto das motas '
        'comparáveis já pede menos do que isso.',
      );
    });

    test("a dealer's trade-in is the floor when it is more", () {
      final prices = salePrices(
        const BikeValue(
          comparableCount: 12,
          estimate: 7000,
          low: 5000,
          high: 7600,
        ),
        null,
      )!;
      expect(prices.floor, 5600);
      expect(prices.floorIsTradeIn, isTrue);
      expect(
        saleFloorLine(prices, language: AppLanguage.english),
        "Don't accept less than ${Formatters.price(5600, language: AppLanguage.english)}: "
        "it's what a dealer would give as a trade-in.",
      );
    });

    test('never above the asking price, and none with too few ads', () {
      final prices = salePrices(
        const BikeValue(comparableCount: 3, estimate: 7000, low: 7600),
        null,
      )!;
      expect(prices.floor, prices.asking);
      expect(
        salePrices(const BikeValue(comparableCount: 2, estimate: 7000), null),
        isNull,
      );
    });
  });

  group('best month', () {
    test('only months with enough ads count; the earlier wins a tie', () {
      expect(
        bestSaleMonth([
          _month(4, 29, 29),
          _month(5, 40, 20),
          _month(6, 50, 25),
        ]),
        _month(5, 40, 20),
      );
      expect(bestSaleMonth([_month(4, 10, 5)]), isNull);
      expect(bestSaleMonth(const []), isNull);
    });

    test('the lines in both languages', () {
      final months = [_month(3, 100, 30), _month(5, 100, 50)];
      expect(saleMonthLines(months, DateTime(2026, 5, 3)), [
        'O melhor mês para anunciar é maio: 50 % das motas anunciadas nesse '
            'mês venderam-se no primeiro mês (média do ano: 40 %).',
        'É o mês em que estamos: bom momento para anunciar.',
        'Para já, só há anúncios suficientes de 2 meses do ano: a resposta '
            'pode mudar.',
      ]);
      expect(
        saleMonthLines(
          [for (var m = 1; m <= 12; m++) _month(m, 100, m == 9 ? 60 : 30)],
          DateTime(2026, 5, 3),
          language: AppLanguage.english,
        ),
        [
          'The best month to advertise is September: 60% of the bikes '
              'advertised that month sold within a month '
              "(the year's average: 33%).",
        ],
      );
      expect(saleMonthLines(const [], DateTime(2026, 5, 3)), [
        'Ainda há poucos anúncios para dizer qual é o melhor mês para anunciar.',
      ]);
    });

    test('every month has a name', () {
      for (final language in AppLanguage.values) {
        expect(monthKeys, hasLength(12));
        for (final key in monthKeys) {
          final name = language.messages.monthName(month: key);
          expect(name, isNot(key), reason: '$language $key');
        }
      }
    });

    test('reads a row', () {
      expect(
        SaleMonth.fromRow(const {
          'month': 5,
          'ads': 40,
          'sold_within_30': 20,
          'sold_pct': 50.0,
        }),
        const SaleMonth(month: 5, ads: 40, soldWithin30: 20, soldPct: 50),
      );
      expect(SaleMonth.fromRow(const {'month': 13}), isNull);
      expect(SaleMonth.fromRow(const {}), isNull);
    });
  });

  group('the ad', () {
    test('in Portuguese, with only what the app knows', () {
      expect(
        saleAdText(_bike(eClutch: true), mileage: 18000, asking: 7350),
        'Honda CB650R E-Clutch de 2021 · ${Formatters.mileage(18000)}\n'
        '\n'
        'Vendo a minha Honda CB650R E-Clutch de 2021, com '
        '${Formatters.mileage(18000)}.\n'
        'Preço: ${_price(7350)}.',
      );
      expect(
        saleAdText(_bike()),
        'Honda CB650R de 2021\n\nVendo a minha Honda CB650R de 2021.',
      );
    });

    // N.210: the latest of each job, never a cost, a workshop or a note.
    test('with the latest of each job logged', () {
      final km = Formatters.mileage(14500);
      expect(
        saleAdText(_bike(services: _log), asking: 7350),
        'Honda CB650R de 2021\n'
        '\n'
        'Vendo a minha Honda CB650R de 2021.\n'
        '\n'
        'Manutenção registada:\n'
        '- Revisão: 03/2024, aos $km\n'
        '- Pneus: 05/2023\n'
        '\n'
        'Preço: ${_price(7350)}.',
      );
      expect(saleAdText(_bike(services: _log)), endsWith('- Pneus: 05/2023'));
    });
  });

  group('the history for buyers (N.210)', () {
    test('every job, the latest first, without costs or notes', () {
      expect(
        saleHistoryText(_bike(services: _log)),
        'Histórico de manutenção: Honda CB650R de 2021\n'
        '\n'
        '${Formatters.date(DateTime(2024, 3, 12))} · '
        '${Formatters.mileage(14500)} · Revisão · Moto Sul\n'
        '${Formatters.date(DateTime(2023, 5, 2))} · Pneus\n'
        '${Formatters.date(DateTime(2023, 4, 20))} · '
        '${Formatters.mileage(9000)} · Revisão',
      );
      expect(saleHistoryText(_bike(services: _log)), isNot(contains('912')));
      expect(saleHistoryText(_bike()), isNull);
    });
  });

  group('the costly jobs before advertising (N.210)', () {
    final today = DateTime(2023, 6, 1);

    test("due soon and worth a buyer's discount", () {
      expect(
        saleJobsDue(_bike(), mileage: 9500, today: today).map((d) => d.kind),
        unorderedEquals([MaintenanceKind.service, MaintenanceKind.tyres]),
      );
      // A service logged at 9 000 km moves the next one to 19 000.
      expect(
        saleJobsDue(
          _bike(
            services: [_done('s', .service, DateTime(2023, 5, 20), km: 9000)],
          ),
          mileage: 9500,
          today: today,
        ).map((d) => d.kind),
        [MaintenanceKind.tyres],
      );
      // Far from any: nothing to say.
      expect(saleJobsDue(_bike(), mileage: 2000, today: today), isEmpty);
    });

    test('says what is left and about what it costs', () {
      final soon = saleJobsDue(
        _bike(),
        mileage: 9500,
        today: today,
      ).firstWhere((d) => d.kind == .service);
      expect(
        saleJobLine(soon),
        'Revisão: faltam ${Formatters.mileage(500)}, cerca de ${_price(180)}',
      );
      final now = saleJobsDue(
        _bike(),
        mileage: 10000,
        today: today,
      ).firstWhere((d) => d.kind == .service);
      expect(
        saleJobLine(now, language: AppLanguage.english),
        'Service: due now, about '
        '${Formatters.price(180, language: AppLanguage.english)}',
      );
    });
  });

  group('upgrade', () {
    test('same year or newer, from the value up to the extra', () {
      final filters = upgradeFilters(_bike(), 7020, 2000);
      expect(filters.minYear, 2021);
      expect(filters.minPrice, 7000);
      expect(filters.maxPrice, 9000);
      expect(
        upgradeButtonText(_bike(), 7020, 2000, language: AppLanguage.english),
        'See bikes from 2021 or newer up to '
        '${Formatters.price(9000, language: AppLanguage.english)}',
      );
    });
  });

  test('checklists in both languages', () {
    for (final language in AppLanguage.values) {
      expect(salePhotoChecklist(language: language), hasLength(5));
      expect(saleDocumentChecklist(language: language), hasLength(6));
    }
  });

  test('a checklist line: how many, then how many are done (N.219)', () {
    expect(saleChecklistLine(0, 5), '5 coisas a tratar');
    expect(saleChecklistLine(2, 5), '2 de 5 feitas');
    expect(saleChecklistLine(0, 1, language: .english), '1 thing to do');
    expect(saleChecklistLine(6, 6, language: .english), '6 of 6 done');
  });
}
