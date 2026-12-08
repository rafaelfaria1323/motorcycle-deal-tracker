import 'package:collector/collector.dart';
import 'package:test/test.dart';

/// Holds stored embeddings: those not yet scored with the asked labels
/// come back in order, as `photo_features_to_rescore` returns them.
class _Store implements PhotoStore {
  _Store(this.rows);

  final List<PhotoToRescore> rows;
  final rescored = <String, String>{};
  final stored = <PhotoRescore>[];
  final limits = <int>[];

  @override
  Future<List<PhotoToRescore>> photoFeaturesToRescore(
    String model,
    String labels,
    int limit,
  ) async {
    limits.add(limit);
    return [
      for (final r in rows)
        if (rescored['${r.id}/${r.photo}'] != labels) r,
    ].take(limit).toList();
  }

  @override
  Future<int> storePhotoRescores(
    String model,
    String labels,
    List<PhotoRescore> photos,
  ) async {
    for (final p in photos) {
      rescored['${p.id}/${p.photo}'] = labels;
    }
    stored.addAll(photos);
    return photos.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Scores `bad` as unreadable and fails on `fail`.
class _Examiner implements PhotoExaminer {
  _Examiner({this.labels = 'v2'});

  @override
  final String? labels;

  var asked = 0;

  @override
  String get model => 'test-model';

  @override
  Future<Map<String, double>?> rescore(String features) async {
    asked++;
    return switch (features) {
      'bad' => null,
      'fail' => throw const PhotoExaminerFailed('gone'),
      _ => {'rust': 0.25, 'ok': 0.75},
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<PhotoToRescore> _rows(int count, {String features = 'AAE='}) => [
  for (var i = 0; i < count; i++) (id: 'l$i', photo: 0, features: features),
];

void main() {
  test('scores every stored photo again, a batch at a time, up to the '
      'most a run', () async {
    final store = _Store(_rows(7));
    final log = StringBuffer();
    expect(
      await rescorePhotos(store, _Examiner(), max: 5, batch: 2, out: log),
      5,
    );
    expect(store.limits, [2, 2, 1]);
    expect(store.stored.first.scores, {'rust': 0.25, 'ok': 0.75});
    expect('$log', contains('rescored with v2 for 5 photo(s)'));

    // The next run takes the rest, then finds nothing.
    expect(await rescorePhotos(store, _Examiner(), out: StringBuffer()), 2);
    expect(await rescorePhotos(store, _Examiner(), out: StringBuffer()), 0);
  });

  test('nothing without labels from the examiner', () async {
    final store = _Store(_rows(3));
    expect(await rescorePhotos(store, _Examiner(labels: null)), 0);
    expect(store.limits, isEmpty);
  });

  test('unreadable embeddings stop the run instead of coming back', () async {
    final store = _Store(_rows(3, features: 'bad'));
    final examiner = _Examiner();
    final log = StringBuffer();
    expect(await rescorePhotos(store, examiner, batch: 2, out: log), 0);
    expect(examiner.asked, 2);
    expect('$log', contains('0 photo(s), 2 unreadable'));
  });

  test('a failed examiner keeps what was scored and stops', () async {
    final store = _Store([
      ..._rows(2),
      (id: 'x', photo: 1, features: 'fail'),
      ..._rows(1),
    ]);
    final log = StringBuffer();
    expect(await rescorePhotos(store, _Examiner(), out: log), 2);
    expect('$log', contains('Photo rescoring stopped'));
  });
}
