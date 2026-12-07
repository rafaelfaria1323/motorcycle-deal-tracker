import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/app_language.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/owned_bike.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/handover_text.dart';

OwnedBike _bike({Set<String> done = const {}}) => OwnedBike(
  id: 'b1',
  purchase: OwnedBikeDraft(
    motorcycleId: 'mt07',
    year: 2021,
    boughtOn: DateTime(2026, 12, 7),
  ),
  brand: 'Yamaha',
  model: 'MT-07',
  handoverDone: done,
);

void main() {
  test('seven points in two groups, with stable keys', () {
    final sections = handoverChecklist(_bike());
    expect(sections.map((s) => s.title), [
      'No dia da entrega',
      'Nos dias seguintes',
    ]);
    expect(handoverKeys(_bike()), [
      'insurance',
      'registration_request',
      'sale_note',
      'papers_keys',
      'registered',
      'iuc',
      'first_service',
    ]);
    // The registration's hint names its deadline: 60 days after buying.
    expect(sections.last.items.first.hint, contains('05/02/2027'));
    expect(
      handoverChecklist(_bike(), language: AppLanguage.english).first.title,
      'On the day you collect it',
    );
  });

  test('the deadline is 60 days after the purchase', () {
    expect(registrationDeadline(_bike()), DateTime(2027, 2, 5));
  });

  test('shown for 90 days, until every point is done', () {
    expect(handoverShown(_bike(), today: DateTime(2026, 12, 6)), isFalse);
    expect(handoverShown(_bike(), today: DateTime(2026, 12, 7, 20)), isTrue);
    expect(handoverShown(_bike(), today: DateTime(2027, 3, 7)), isTrue);
    expect(handoverShown(_bike(), today: DateTime(2027, 3, 8)), isFalse);
    final all = _bike(done: handoverKeys(_bike()).toSet());
    expect(handoverShown(all, today: DateTime(2026, 12, 8)), isFalse);
    // A key no longer listed is not counted.
    expect(handoverDoneCount(_bike(done: {'insurance', 'old'})), 1);
  });

  test('the summary: how many are done and the deadline', () {
    final today = DateTime(2026, 12, 10);
    expect(
      handoverSummary(_bike(done: {'insurance', 'sale_note'}), today: today),
      'Feitos: 2 de 7. Registo até 05/02/2027.',
    );
    expect(
      handoverSummary(_bike(), today: DateTime(2027, 2, 6)),
      'Feitos: 0 de 7. O prazo do registo acabou a 05/02/2027.',
    );
    expect(
      handoverSummary(_bike(done: {'registered'}), today: DateTime(2027, 2, 6)),
      'Feitos: 1 de 7',
    );
    expect(
      handoverSummary(_bike(), today: today, language: AppLanguage.english),
      'Done: 0 of 7. Registration due by 05/02/2027.',
    );
  });

  test('the deadline is near a week before, and past it, until registered', () {
    expect(
      handoverDeadlineNear(_bike(), today: DateTime(2027, 1, 28)),
      isFalse,
    );
    expect(handoverDeadlineNear(_bike(), today: DateTime(2027, 1, 29)), isTrue);
    expect(handoverDeadlineNear(_bike(), today: DateTime(2027, 2, 20)), isTrue);
    expect(
      handoverDeadlineNear(
        _bike(done: {'registered'}),
        today: DateTime(2027, 2, 20),
      ),
      isFalse,
    );
  });
}
