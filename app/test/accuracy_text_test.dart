import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/accuracy/domain/estimate_accuracy.dart';
import 'package:motorcycle_deal_tracker/features/accuracy/presentation/accuracy_text.dart';

EstimateAccuracy _month(DateTime month, {int ads = 120, double? gap = 8.5}) =>
    EstimateAccuracy(
      month: month,
      ads: ads,
      models: 18,
      medianGapPct: gap,
      within10Pct: 58,
      within20Pct: 84,
      abovePct: 45,
    );

void main() {
  final today = DateTime(2026, 12, 3);

  group('accuracyHeadlineMonth', () {
    test('leads with the latest month that has ended', () {
      final months = [
        _month(DateTime(2026, 12)),
        _month(DateTime(2026, 11)),
        _month(DateTime(2026, 10)),
      ];
      expect(accuracyHeadlineMonth(months, today), months[1]);
    });

    test('has none while only this month has sales', () {
      expect(
        accuracyHeadlineMonth([_month(DateTime(2026, 12))], today),
        isNull,
      );
      expect(accuracyHeadlineMonth(const [], today), isNull);
    });
  });

  group('accuracySummary', () {
    test('says how close half of the likely sales came, in both languages', () {
      final month = _month(DateTime(2026, 11));
      expect(accuracySummary(month), [
        'Em 11/2026, metade das 120 motas que provavelmente se venderam '
            'pedia, no fim, até 8,5 % acima ou abaixo da nossa estimativa.',
        '58 % ficaram a menos de 10 % e 84 % a menos de 20 %.',
        '45 % pediam mais do que a nossa estimativa; as restantes, o mesmo '
            'ou menos.',
      ]);
      expect(accuracySummary(month, language: .english), [
        'In 11/2026, half of the 120 bikes that likely sold were last asking '
            'within 8.5 % of our estimate, above or below.',
        '58 % were within 10 % and 84 % within 20 %.',
        '45 % were asking more than our estimate; the rest the same or less.',
      ]);
    });

    test('gives no figure for too few sales', () {
      expect(accuracySummary(_month(DateTime(2026, 11), ads: 1)), [
        'Em 11/2026, só 1 mota se vendeu, provavelmente: ainda poucas para '
            'um número fiável.',
      ]);
      expect(
        accuracySummary(
          _month(DateTime(2026, 11), ads: 12),
          language: .english,
        ),
        [
          'In 11/2026, only 12 bikes likely sold: too few for a reliable figure.',
        ],
      );
      expect(
        accuracySummary(_month(DateTime(2026, 11), gap: null)).single,
        startsWith('Em 11/2026, só 120 motas'),
      );
    });

    test('says when no month has ended yet', () {
      expect(accuracySummary(null), [
        'Ainda não há um mês completo de vendas prováveis. Volte no início '
            'do próximo mês.',
      ]);
    });
  });

  test('accuracyMonthLine marks the month still filling', () {
    expect(
      accuracyMonthLine(_month(DateTime(2026, 11)), today),
      '11/2026: metade a menos de 8,5 %; 120 motas',
    );
    expect(
      accuracyMonthLine(
        _month(DateTime(2026, 12), ads: 1),
        today,
        language: .english,
      ),
      '12/2026 (so far): half within 8.5 %; 1 bike',
    );
    expect(
      accuracyMonthLine(_month(DateTime(2026, 10), gap: null), today),
      '10/2026: metade a menos de —; 120 motas',
    );
  });

  test('a row reads from the table', () {
    expect(
      EstimateAccuracy.fromRow({
        'month': '2026-11-01',
        'ads': 120,
        'models': 18,
        'median_gap_pct': 8.5,
        'within_10_pct': 58,
        'within_20_pct': 84.0,
        'above_pct': 45,
      }),
      _month(DateTime(2026, 11)),
    );
    expect(EstimateAccuracy.fromRow({'month': null}), isNull);
  });
}
