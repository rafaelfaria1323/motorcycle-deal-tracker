import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/app_language.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/photo_hint_report.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/collection_status_text.dart';

PhotoHintReport _report({
  Map<String, int> labels = const {'v2': 10},
  List<PhotoHintCount> codes = const [],
  int markedProblem = 0,
  int problemCaught = 0,
  int markedFine = 0,
  int fineFlagged = 0,
  PhotoClassifierSummary? classifier,
}) => PhotoHintReport(
  photos: labels.values.fold(0, (a, b) => a + b),
  labels: labels,
  codes: codes,
  markedProblem: markedProblem,
  problemCaught: problemCaught,
  markedFine: markedFine,
  fineFlagged: fineFlagged,
  classifier: classifier,
);

void main() {
  test('reads what photo_hint_report() returns', () {
    final report = PhotoHintReport.fromJson({
      'photos': 3,
      'labels': [
        {'labels': 'v2', 'photos': 2},
        {'labels': 'v1', 'photos': 1},
      ],
      'codes': [
        {'code': 'rust', 'photos': 2, 'marked_problem': 1, 'marked_fine': 1},
      ],
      'marked_problem': 2,
      'problem_caught': 1,
      'marked_fine': 1,
      'fine_flagged': 1,
      'classifier': {
        'samples': 24,
        'problems': 12,
        'accuracy': 0.75,
        'trained_at': '2026-12-01T10:00:00+00:00',
      },
    });
    expect(report.labels, {'v2': 2, 'v1': 1});
    expect(report.codes.single.markedFine, 1);
    expect(report.classifier!.accuracy, 0.75);
    expect(
      PhotoHintReport.fromJson({'photos': 0, 'labels': [], 'codes': []})
          .classifier,
      isNull,
    );
  });

  test('without marks it asks for them, and says nothing was learned', () {
    final lines = photoHintReportLines(_report());
    expect(lines.first.text, contains('marque 20 a 30'));
    expect(lines.any((l) => l.warning), isFalse);
    expect(lines.map((l) => l.text), contains(contains('Ainda não aprendeu')));
    expect(lines.last.text, '10 fotos examinadas, com as descrições v2');
  });

  test('few caught or many flagged turn red, once enough are marked', () {
    final weak = photoHintReportLines(
      _report(
        markedProblem: 6,
        problemCaught: 2,
        markedFine: 6,
        fineFlagged: 3,
      ),
    );
    expect(
      weak[0].text,
      'Marcadas com problema: as pistas apanharam 2 de 6 (33 %)',
    );
    expect(weak[0].warning, isTrue);
    expect(weak[1].text, contains('assinalaram 3 de 6 (50 %)'));
    expect(weak[1].warning, isTrue);

    final few = photoHintReportLines(
      _report(markedProblem: 2, markedFine: 2, fineFlagged: 2),
    );
    expect(few.take(2).any((l) => l.warning), isFalse);

    final good = photoHintReportLines(
      _report(
        markedProblem: 6,
        problemCaught: 5,
        markedFine: 9,
        fineFlagged: 1,
      ),
    );
    expect(good.take(2).any((l) => l.warning), isFalse);
  });

  test('a hint marked fine more often than a problem misfires', () {
    final lines = photoHintReportLines(
      _report(
        codes: const [
          PhotoHintCount(
            code: 'missing_parts',
            photos: 41,
            markedProblem: 1,
            markedFine: 6,
          ),
          PhotoHintCount(
            code: 'rust',
            photos: 3,
            markedProblem: 0,
            markedFine: 0,
          ),
          PhotoHintCount(
            code: 'something_new',
            photos: 1,
            markedProblem: 0,
            markedFine: 0,
          ),
        ],
      ),
      language: .english,
    );
    final missing = lines.firstWhere((l) => l.text.startsWith('Possible m'));
    expect(
      missing.text,
      'Possible missing parts: 41 photos; of those marked, 1 a problem and '
      '6 fine',
    );
    expect(missing.warning, isTrue);
    final rust = lines.firstWhere((l) => l.text.startsWith('Possible rust'));
    expect(rust.text, 'Possible rust: 3 photos');
    expect(rust.warning, isFalse);
    // A code this build has no words for is left out.
    expect(lines.where((l) => l.text.contains('something_new')), isEmpty);
  });

  test('the classifier, and the photos still on earlier descriptions', () {
    final lines = photoHintReportLines(
      _report(
        labels: const {'v1': 4, 'v2': 30},
        markedProblem: 1,
        classifier: PhotoClassifierSummary(
          samples: 24,
          problems: 12,
          accuracy: 0.75,
          trainedAt: DateTime(2026, 12, 1, 12),
        ),
      ),
      language: .english,
    );
    expect(
      lines.map((l) => l.text),
      contains(
        'Learned from 24 marks (12 a problem) on 01/12/2026; 75% right on '
        'photos it did not see',
      ),
    );
    expect(
      lines.last.text,
      '34 photos examined: 30 with the v2 descriptions, 4 with earlier ones, '
      'updated by the next run',
    );
  });
}
