import 'dart:io';

import '../store/photo_store.dart';
import 'photo_examiner.dart';

/// A stored photo embedding to score again (N.222).
typedef PhotoToRescore = ({String id, int photo, String features});

/// A photo's scores with today's descriptions (N.222).
typedef PhotoRescore = ({String id, int photo, Map<String, double> scores});

/// Scores the stored embeddings again when the examiner's descriptions
/// (`labels`) changed since they were scored (N.222), so older listings get
/// the new hints without reading any photo again: at most [max] photos a
/// run, stored [batch] at a time, the live listings' first. Returns how
/// many photos were stored; stops quietly when the examiner fails, the
/// rest wait for the next run.
Future<int> rescorePhotos(
  PhotoStore store,
  PhotoExaminer examiner, {
  int max = 3000,
  int batch = 500,
  StringSink? out,
}) async {
  final log = out ?? stdout;
  final labels = examiner.labels;
  if (labels == null) return 0;
  var stored = 0;
  var unreadable = 0;
  try {
    while (stored + unreadable < max) {
      final rows = await store.photoFeaturesToRescore(
        examiner.model,
        labels,
        batch < max - stored - unreadable ? batch : max - stored - unreadable,
      );
      if (rows.isEmpty) break;
      final scored = <PhotoRescore>[];
      try {
        for (final r in rows) {
          final scores = await examiner.rescore(r.features);
          if (scores == null) {
            unreadable++;
          } else {
            scored.add((id: r.id, photo: r.photo, scores: scores));
          }
        }
      } finally {
        stored += await store.storePhotoRescores(
          examiner.model,
          labels,
          scored,
        );
      }
      // Rows it could not read come back each time: stop rather than loop.
      if (scored.isEmpty) break;
    }
  } on PhotoExaminerFailed catch (e) {
    log.writeln('Photo rescoring stopped: $e; the rest wait.');
  }
  if (stored > 0 || unreadable > 0) {
    log.writeln(
      'Photo hints rescored with $labels for $stored photo(s)'
      '${unreadable == 0 ? '' : ', $unreadable unreadable'}.',
    );
  }
  return stored;
}
