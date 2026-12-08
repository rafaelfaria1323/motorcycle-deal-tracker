import 'package:equatable/equatable.dart';

/// How often one photo hint fires and how the admins marked those photos.
class const PhotoHintCount({
  required final String code,
  required final int photos,
  required final int markedProblem,
  required final int markedFine,
}) extends Equatable {
  @override
  List<Object?> get props => [code, photos, markedProblem, markedFine];
}

/// The classifier learned from the admins' marks (P.3).
class const PhotoClassifierSummary({
  required final int samples,
  required final int problems,
  final double? accuracy,
  required final DateTime trainedAt,
}) extends Equatable {
  @override
  List<Object?> get props => [samples, problems, accuracy, trainedAt];
}

/// The photo hints against the admins' marks (N.222, admins only): the
/// photos examined by the descriptions that scored them, each hint, the
/// marked photos the hints caught or flagged, and the classifier.
class const PhotoHintReport({
  required final int photos,
  required final Map<String, int> labels,
  required final List<PhotoHintCount> codes,
  required final int markedProblem,
  required final int problemCaught,
  required final int markedFine,
  required final int fineFlagged,
  final PhotoClassifierSummary? classifier,
}) extends Equatable {
  /// What `photo_hint_report()` returns.
  factory PhotoHintReport.fromJson(Map<String, dynamic> json) {
    int count(Object? value) => (value as num?)?.toInt() ?? 0;
    return PhotoHintReport(
      photos: count(json['photos']),
      labels: {
        for (final l in (json['labels'] as List<dynamic>? ?? const []))
          if (l case {'labels': final String name, 'photos': final num n})
            name: n.toInt(),
      },
      codes: [
        for (final row in (json['codes'] as List<dynamic>? ?? const []))
          if (row case final Map<String, dynamic> c)
            PhotoHintCount(
              code: c['code'] as String,
              photos: count(c['photos']),
              markedProblem: count(c['marked_problem']),
              markedFine: count(c['marked_fine']),
            ),
      ],
      markedProblem: count(json['marked_problem']),
      problemCaught: count(json['problem_caught']),
      markedFine: count(json['marked_fine']),
      fineFlagged: count(json['fine_flagged']),
      classifier: switch (json['classifier']) {
        final Map<String, dynamic> c => PhotoClassifierSummary(
          samples: count(c['samples']),
          problems: count(c['problems']),
          accuracy: (c['accuracy'] as num?)?.toDouble(),
          trainedAt: DateTime.parse(c['trained_at'] as String),
        ),
        _ => null,
      },
    );
  }

  @override
  List<Object?> get props => [
    photos,
    labels,
    codes,
    markedProblem,
    problemCaught,
    markedFine,
    fineFlagged,
    classifier,
  ];
}
