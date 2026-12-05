import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/formatters.dart';
import 'package:motorcycle_deal_tracker/features/valuation/data/repositories/supabase_owned_bikes_repository.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/ownership_cost.dart';

// A minha mota's maintenance (N.177, N.208): each job by the km and/or
// the time, from its latest log or else the purchase.
final _today = DateTime(2026, 12, 5);

OwnedBikeDraft _purchase({DateTime? on, int? km}) => OwnedBikeDraft(
  motorcycleId: 'cb125r',
  year: 2021,
  boughtOn: on ?? _today,
  mileageAtPurchase: km,
);

ServiceRecord _log(
  MaintenanceKind job,
  DateTime on, {
  int? km,
  String id = 's1',
}) => (id: id, done: ServiceDraft(job: job, doneOn: on, km: km));

List<MaintenanceDue> _due({
  int? km,
  DateTime? bought,
  List<ServiceRecord> services = const [],
}) => nextMaintenance(
  mileage: km,
  table: smallBikeCosts,
  purchase: _purchase(on: bought),
  today: _today,
  services: services,
);

MaintenanceDue _job(List<MaintenanceDue> due, MaintenanceKind kind) =>
    due.firstWhere((d) => d.kind == kind);

String _km(int v) => Formatters.mileage(v);

void main() {
  group('nextMaintenance by the km', () {
    test('without a log, the next multiple of each interval', () {
      final due = _due(km: 14500);
      final service = _job(due, .service);
      expect(service.atKm, 18000);
      expect(service.inKm, 3500);
      expect(_job(due, .valveCheck).atKm, 24000);
      expect(_job(due, .valveCheck).cost, smallBikeCosts.valveCheck);
      expect(_job(due, .tyres).atKm, 24000);
      expect(_job(due, .chain).atKm, 20000);
    });

    test('right on an interval is due now, its bar full, first', () {
      final due = _due(km: 24000);
      expect(due.first.inKm, 0);
      expect(maintenanceIsDue(due.first), isTrue);
      expect(maintenanceLeftText(due.first), 'já');
      expect(maintenanceProgress(due.first), 1);
      expect(maintenanceSoon(due.first), isTrue);
    });

    test('a log moves the bar: from its km, not the schedule', () {
      final due = _due(
        km: 14500,
        services: [_log(.service, DateTime(2026, 11, 1), km: 14000)],
      );
      final service = _job(due, .service);
      expect(service.atKm, 20000);
      expect(service.inKm, 5500);
      expect(service.last?.km, 14000);
    });

    test('the latest log of the job counts', () {
      final due = _due(
        km: 14500,
        services: [
          _log(.service, DateTime(2026, 3, 1), km: 9000, id: 'a'),
          _log(.service, DateTime(2026, 11, 1), km: 14000, id: 'b'),
          _log(.tyres, DateTime(2026, 11, 20), km: 14400, id: 'c'),
        ],
      );
      expect(_job(due, .service).atKm, 20000);
      expect(_job(due, .tyres).atKm, 14400 + smallBikeCosts.tyreLifeKm);
    });

    test('past the km logged plus the interval is due', () {
      final due = _due(
        km: 21000,
        services: [_log(.service, DateTime(2026, 11, 1), km: 14000)],
      );
      expect(_job(due, .service).inKm, 0);
      expect(maintenanceIsDue(_job(due, .service)), isTrue);
    });
  });

  group('nextMaintenance by the time (N.208)', () {
    test('the yearly service, brake fluid at 2 years, tyres at 5', () {
      final due = _due(km: 1000);
      expect(_job(due, .service).by, DateTime(2027, 12, 5));
      expect(_job(due, .brakeFluid).by, DateTime(2028, 12, 5));
      expect(_job(due, .tyres).by, DateTime(2031, 12, 5));
      expect(_job(due, .valveCheck).by, isNull);
      expect(_job(due, .chain).by, isNull);
      expect(_job(due, .brakeFluid).atKm, isNull);
      expect(_job(due, .brakeFluid).cost, brakeFluidCost);
    });

    test('from the purchase, then from the latest log', () {
      final bought = _due(km: 1000, bought: DateTime(2025, 1, 10));
      expect(maintenanceIsDue(_job(bought, .service)), isTrue);
      final logged = _due(
        km: 1000,
        bought: DateTime(2025, 1, 10),
        services: [_log(.service, DateTime(2026, 6, 1), km: 800)],
      );
      expect(_job(logged, .service).by, DateTime(2027, 6, 1));
      expect(maintenanceIsDue(_job(logged, .service)), isFalse);
    });

    test('a year without riding is still due, first', () {
      final due = _due(km: 1000, bought: DateTime(2025, 12, 1));
      expect(due.first.kind, MaintenanceKind.service);
      expect(due.first.inKm, greaterThan(0));
      expect(due.first.inDays, 0);
      expect(maintenanceLeftText(due.first), 'já');
      expect(maintenanceProgress(due.first), 1);
    });

    test('without km, only the jobs that go by time', () {
      final due = _due(km: null);
      expect(due.map((d) => d.kind).toSet(), {
        MaintenanceKind.service,
        MaintenanceKind.brakeFluid,
        MaintenanceKind.tyres,
      });
      expect(due.every((d) => d.atKm == null), isTrue);
    });

    test('the bar follows the limit further along', () {
      // 11 of 12 months gone, 1 000 of 6 000 km.
      final due = _job(_due(km: 1000, bought: DateTime(2026, 1, 5)), .service);
      expect(maintenanceProgress(due), closeTo(334 / 365, 0.01));
      expect(maintenanceSoon(due), isTrue);
      expect(maintenanceLeftText(due), 'faltam 31 dias');
      expect(maintenanceLeftText(due, language: .english), '31 days to go');
    });

    test('the time left: days under 60, then months', () {
      final soon = _job(_due(km: 100, bought: DateTime(2025, 12, 6)), .service);
      expect(maintenanceLeftText(soon), 'falta 1 dia');
      final far = _job(
        _due(km: 100, bought: DateTime(2026, 6, 5)),
        .brakeFluid,
      );
      expect(far.inDays, 548);
      expect(maintenanceLeftText(far), 'faltam 18 meses');
      expect(maintenanceLeftText(far, language: .english), '18 months to go');
    });

    test('the km left when they come first', () {
      final due = _job(_due(km: 5000), .service);
      expect(maintenanceLeftText(due), 'faltam ${_km(1000)}');
      expect(
        maintenanceLeftText(due, language: .english),
        '${Formatters.mileage(1000, language: .english)} to go',
      );
    });
  });

  group('the bar (N.177)', () {
    test('the interval gone, amber in its last tenth', () {
      final every = smallBikeCosts.serviceIntervalKm;
      final fresh = _job(_due(km: 1), .service);
      expect(fresh.everyKm, every);
      expect(maintenanceProgress(fresh), closeTo(1 / every, 1e-9));
      expect(maintenanceSoon(fresh), isFalse);

      final close = _job(_due(km: every - every ~/ 10), .service);
      expect(maintenanceProgress(close), closeTo(0.9, 0.001));
      expect(maintenanceSoon(close), isTrue);

      final notYet = _job(_due(km: every - every ~/ 10 - 1), .service);
      expect(maintenanceSoon(notYet), isFalse);
    });
  });

  group('the texts', () {
    test('names every job in both languages', () {
      expect(maintenanceKindName(.service), 'Revisão');
      expect(maintenanceKindName(.brakeFluid), 'Líquido dos travões');
      expect(maintenanceKindName(.tyres), 'Pneus');
      expect(maintenanceKindName(.chain), 'Kit de transmissão');
      expect(
        maintenanceKindName(.chain, language: .english),
        'Chain and sprockets',
      );
    });

    test('when it falls due: the km, the month or both', () {
      final cost = roughPrice(smallBikeCosts.service);
      final due = _due(km: 14500);
      expect(
        maintenanceDetailText(_job(due, .service)),
        'aos ${_km(18000)} ou até 12/2027 · cerca de $cost',
      );
      expect(
        maintenanceDetailText(_job(due, .valveCheck)),
        'aos ${_km(24000)} · cerca de '
        '${roughPrice(smallBikeCosts.valveCheck)}',
      );
      expect(
        maintenanceDetailText(_job(due, .brakeFluid)),
        'até 12/2028 · cerca de ${roughPrice(brakeFluidCost)}',
      );
      expect(
        maintenanceDetailText(_job(due, .brakeFluid), language: .english),
        'by 12/2028 · about '
        '${roughPrice(brakeFluidCost, language: .english)}',
      );
    });

    test('the last time it was done', () {
      final none = _job(_due(km: 1000), .service);
      expect(maintenanceLastText(none), 'Ainda sem registo');
      final logged = _job(
        _due(
          km: 1000,
          services: [_log(.service, DateTime(2026, 11, 2), km: 900)],
        ),
        .service,
      );
      expect(
        maintenanceLastText(logged),
        'Última vez: 02/11/2026, aos ${_km(900)}',
      );
      final noKm = _job(
        _due(km: 1000, services: [_log(.brakeFluid, DateTime(2026, 11, 2))]),
        .brakeFluid,
      );
      expect(maintenanceLastText(noKm), 'Última vez: 02/11/2026');
      expect(
        maintenanceLastText(noKm, language: .english),
        'Last done: 02/11/2026',
      );
    });

    test('a history row', () {
      final done = ServiceDraft(
        job: .tyres,
        doneOn: DateTime(2026, 4, 3),
        km: 12000,
        cost: 245.5,
        workshop: 'Oficina Silva',
      );
      expect(serviceWhenText(done), '03/04/2026 · ${_km(12000)}');
      expect(
        serviceExtraText(done),
        '${Formatters.price(245.5)} · Oficina Silva',
      );
      expect(
        serviceExtraText(ServiceDraft(job: .chain, doneOn: _today)),
        isNull,
      );
    });
  });

  group('parseService', () {
    ServiceDraft? parse({
      String km = '',
      String cost = '',
      String workshop = '',
      String note = '',
    }) => parseService(
      job: .service,
      doneOn: DateTime(2026, 11, 2, 15, 30),
      km: km,
      cost: cost,
      workshop: workshop,
      note: note,
    );

    test('everything but the job and the day may stay blank', () {
      expect(
        parse(),
        ServiceDraft(job: .service, doneOn: DateTime(2026, 11, 2)),
      );
      expect(parse(workshop: '  ', note: ' ')?.workshop, isNull);
    });

    test('the km and the cost as typed', () {
      expect(parse(km: '14 500')?.km, 14500);
      expect(parse(km: '14.500')?.km, 14500);
      expect(parse(cost: '45')?.cost, 45);
      expect(parse(cost: '45,50')?.cost, 45.5);
      expect(parse(cost: '1.200')?.cost, 1200);
      expect(parse(cost: '1 200,5')?.cost, 1200.5);
    });

    test('out of the limits, or not a number, is refused', () {
      expect(parse(km: '600000'), isNull);
      expect(parse(km: 'abc'), isNull);
      expect(parse(cost: '200000'), isNull);
      expect(parse(cost: '12,345'), isNull);
    });

    test('the workshop and the note are trimmed and cut to fit', () {
      final draft = parse(workshop: ' ${'a' * 100} ', note: 'b' * 600);
      expect(draft?.workshop, hasLength(80));
      expect(draft?.note, hasLength(500));
    });
  });

  group('readingFromService (N.206, N.208)', () {
    OwnedBike bike({OdometerReading? reading, int? atPurchase}) => OwnedBike(
      id: 'b1',
      purchase: _purchase(on: DateTime(2026, 1, 1), km: atPurchase),
      brand: 'Honda',
      model: 'CB125R',
      odometer: reading,
    );
    ServiceDraft job(DateTime on, int? km) =>
        ServiceDraft(job: .service, doneOn: on, km: km);

    test('a job with the latest km is the new reading', () {
      expect(readingFromService(bike(), job(DateTime(2026, 11, 2), 14000)), (
        km: 14000,
        on: DateTime(2026, 11, 2),
      ));
      expect(
        readingFromService(
          bike(reading: (km: 13000, on: DateTime(2026, 11, 2))),
          job(DateTime(2026, 11, 2), 13000),
        ),
        isNotNull,
      );
    });

    test('an older job, fewer km, or none leaves the reading alone', () {
      final read = bike(reading: (km: 13000, on: DateTime(2026, 10, 1)));
      expect(
        readingFromService(read, job(DateTime(2026, 9, 1), 13500)),
        isNull,
      );
      expect(
        readingFromService(read, job(DateTime(2026, 11, 1), 12000)),
        isNull,
      );
      expect(
        readingFromService(read, job(DateTime(2026, 11, 1), null)),
        isNull,
      );
      expect(
        readingFromService(
          bike(atPurchase: 10000),
          job(DateTime(2026, 11, 1), 9000),
        ),
        isNull,
      );
    });
  });

  group('the log rows (N.208)', () {
    test('read the latest first, an unknown job left out', () {
      final services = servicesFrom([
        {
          'id': 'a',
          'job': 'service',
          'done_on': '2026-03-01',
          'km': 9000,
          'cost': 130,
          'workshop': null,
          'note': null,
        },
        {'id': 'b', 'job': 'brake_fluid', 'done_on': '2026-11-02'},
        {'id': 'c', 'job': 'paint', 'done_on': '2026-12-01'},
      ]);
      expect(services.map((s) => s.id), ['b', 'a']);
      expect(services.last.done.cost, 130);
      expect(services.last.done.km, 9000);
      expect(services.first.done.job, MaintenanceKind.brakeFluid);
      expect(servicesFrom(null), isEmpty);
    });

    test('written by their codes', () {
      expect(
        serviceRow(
          'b1',
          ServiceDraft(
            job: .valveCheck,
            doneOn: DateTime(2026, 11, 2, 18),
            km: 24000,
            cost: 180,
          ),
        ),
        {
          'bike_id': 'b1',
          'job': 'valve_check',
          'done_on': '2026-11-02',
          'km': 24000,
          'cost': 180.0,
          'workshop': null,
          'note': null,
        },
      );
      expect(
        SupabaseOwnedBikesRepository.columns,
        contains(
          'owned_bike_services(id, job, done_on, km, cost, workshop, note)',
        ),
      );
    });

    test('every job has its own code, as the table checks', () {
      expect(MaintenanceKind.values.map((k) => k.code), [
        'service',
        'valve_check',
        'brake_fluid',
        'tyres',
        'chain',
      ]);
      expect(MaintenanceKind.fromCode('tyres'), MaintenanceKind.tyres);
      expect(MaintenanceKind.fromCode('paint'), isNull);
    });
  });
}
