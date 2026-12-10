import 'package:collector/collector.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Records the store calls an import makes, in order.
class _Store implements ListingStore {
  final calls = <String>[];
  List<String>? removedSeen;
  bool? removedForced;
  List<String>? removedSearches;
  bool? removedIncludeUnkeyed;

  /// The OLX copies whose Standvirtual original is stored (N.70).
  Set<String> copiesToSkip = const {};
  Map<String, String>? copiesAsked;

  @override
  Future<Set<String>> olxCopiesToSkip(Map<String, String> copies) async {
    copiesAsked = copies;
    return copiesToSkip;
  }

  @override
  Future<StoreResult> save(List<NormalizedListing> l, Catalog c) async {
    calls.add('save ${l.length}');
    return StoreResult(
      inserted: l.length,
      alreadyStored: 0,
      duplicatesInInput: 0,
    );
  }

  @override
  Future<int> markSeen(String source, List<String> ids) async {
    calls.add('markSeen ${ids.join(',')}');
    return ids.length;
  }

  @override
  Future<int> rematch(String s, List<NormalizedListing> l, Catalog c) async {
    calls.add('rematch');
    return 0;
  }

  @override
  Future<int> applyListingFacts(
    String s,
    List<NormalizedListing> l, {
    bool photos = false,
  }) async {
    calls.add('applyListingFacts${photos ? ' with photos' : ''}');
    return 0;
  }

  @override
  Future<int> applyPriceChanges(String s, List<NormalizedListing> l) async {
    calls.add('applyPriceChanges');
    return 0;
  }

  @override
  Future<int> setSearchKeys(String s, Map<String, String> keys) async {
    calls.add('setSearchKeys');
    return keys.length;
  }

  @override
  Future<int> applyPricesBeforeDrop(String s, List<NormalizedListing> l) async {
    calls.add('applyPricesBeforeDrop');
    return 0;
  }

  @override
  Future<int> applyListingDates(String s, List<NormalizedListing> l) async {
    calls.add('applyListingDates');
    return 0;
  }

  @override
  Future<int> saveSiteModels(String s, List<SiteModel> models) async {
    calls.add('saveSiteModels ${models.length}');
    return models.length;
  }

  @override
  Future<int> markRemoved(
    String source,
    List<String> seenIds, {
    bool force = false,
    List<String>? searches,
    bool includeUnkeyed = true,
  }) async {
    calls.add('markRemoved');
    removedSeen = seenIds;
    removedForced = force;
    removedSearches = searches;
    removedIncludeUnkeyed = includeUnkeyed;
    return 0;
  }

  @override
  Future<int> markDuplicates() async => 3;

  @override
  Future<int> recalculateScores() async => 12;

  @override
  Future<int> generateAlerts() async => 4;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// No push keys (so nothing is sent) and [answers] valuations waiting.
class _Pushes implements PushStore {
  _Pushes({this.answers = const []});

  final List<BikeValueAnswer> answers;

  @override
  Future<VapidKeys> pushKeys() async => throw StateError('no keys');

  @override
  Future<List<BikeValueAnswer>> answerBikeValues(DateTime startedAt) async =>
      answers;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MappedRecord _mapped(String id) => MappedRecord(id, Mapped(testListing(id)));

/// Two bikes we keep and an old one we reject that is still on the site.
SourceBatch _batch({
  List<ParseIssue> issues = const [],
  List<SiteModel> siteModels = const [],
}) => SourceBatch('olx', issues, [
  _mapped('a'),
  _mapped('b'),
  const MappedRecord('old', Rejected('year 2015 too old'), liveId: 'c'),
], siteModels: siteModels);

void main() {
  final catalog = Catalog(const []);

  test('a dry run only describes the batch', () async {
    final out = StringBuffer();
    final cleanInput = await importBatch(
      _batch(),
      catalog,
      store: null,
      out: out,
    );

    expect(cleanInput, isTrue);
    expect(out.toString(), contains('Mapped 2, rejected 1.'));
    expect(out.toString(), contains('Dry run: nothing was written.'));
  });

  test('the log says what each planned search cost and gave', () async {
    const a = 'https://www.olx.pt/a', b = 'https://www.olx.pt/b';
    final out = StringBuffer();
    await importBatch(
      SourceBatch(
        'olx',
        const [],
        [MappedRecord('a', Mapped(testListing('a')), search: a)],
        manifest: const SearchManifest(
          planned: [a, b],
          files: {'a.html': a},
          pages: {a: 1},
        ),
      ),
      catalog,
      store: null,
      labels: {a: 'yamaha-mt-07, yamaha-r7'},
      out: out,
    );

    expect(
      out.toString(),
      allOf(
        contains(
          'Search (olx): yamaha-mt-07, yamaha-r7 · read 1 of 1 page(s) · '
          '1 ad(s), 0 followed · in full\n',
        ),
        contains(
          'Search (olx): $b · read 0 of ? page(s) · 0 ad(s), 0 followed · '
          'not in full\n',
        ),
      ),
    );
  });

  test('an unmatched ad shows its brand and model, phone numbers masked', () {
    NormalizedListing ad(String model) => NormalizedListing(
      source: 'olx',
      sourceListingId: '1',
      url: 'https://example.com/1',
      brand: 'Honda',
      model: model,
      price: 5000,
      sellerType: SellerType.private,
      images: const [],
    );

    expect(
      unmatchedLabel(ad('NSS 350  Forza')),
      'unmatched "Honda NSS 350 Forza"',
    );
    expect(
      unmatchedLabel(ad('SH 350 ligue 912 345 678')),
      'unmatched "Honda SH 350 ligue …"',
    );
    expect(
      unmatchedLabel(ad('SH 350 ligue 912-345-678')),
      'unmatched "Honda SH 350 ligue …"',
    );
    expect(unmatchedLabel(ad('x' * 80)).length, lessThan(75));
  });

  group('OLX copies of Standvirtual ads (N.70)', () {
    MappedRecord copy(String id, String original) => MappedRecord(
      id,
      const Rejected('copy of a Standvirtual ad'),
      liveId: id,
      copyOf: original,
      ownAd: Mapped(testListing(id)),
    );
    SourceBatch copies() => SourceBatch('olx', const [], [
      _mapped('a'),
      copy('found', 'ID8Q0aaa'),
      copy('missed', 'ID8Q1m16'),
    ]);

    test('only those whose original is stored are skipped', () async {
      final store = _Store()..copiesToSkip = {'found'};
      final out = StringBuffer();
      await importBatch(copies(), catalog, store: store, out: out);

      expect(store.copiesAsked, {'found': 'ID8Q0aaa', 'missed': 'ID8Q1m16'});
      expect(store.calls, contains('save 2'));
      expect(store.calls, contains('markSeen a,missed'));
      expect(
        out.toString(),
        allOf(
          contains(
            'Copies of Standvirtual ads: 2, 1 kept (original not '
            'stored).',
          ),
          contains('  ! found: copy of a Standvirtual ad'),
          contains('Mapped 2, rejected 1.'),
        ),
      );
    });

    test('a dry run keeps skipping them and asks nothing', () async {
      final out = StringBuffer();
      await importBatch(copies(), catalog, store: null, out: out);

      expect(out.toString(), contains('Mapped 1, rejected 2.'));
      expect(out.toString(), isNot(contains('Copies of Standvirtual')));
    });

    test('without copies the store is not asked', () async {
      final store = _Store();
      await importBatch(_batch(), catalog, store: store, out: StringBuffer());

      expect(store.copiesAsked, isNull);
    });
  });

  test('the steps run in order; without --full nothing is removed', () async {
    final store = _Store();
    await importBatch(_batch(), catalog, store: store, out: StringBuffer());

    expect(store.calls, [
      'save 2',
      'markSeen a,b',
      'rematch',
      'applyListingFacts with photos',
      'applyPriceChanges',
      'setSearchKeys',
      'applyPricesBeforeDrop',
      'applyListingDates',
    ]);
  });

  test('the site\'s brand and model lists are stored', () async {
    final store = _Store();
    final out = StringBuffer();
    await importBatch(
      _batch(
        siteModels: const [
          SiteModel(
            makeId: 'yamaha',
            makeName: 'yamaha',
            modelId: 'mt-07',
            modelName: 'MT-07',
          ),
        ],
      ),
      catalog,
      store: store,
      out: out,
    );

    expect(store.calls.last, 'saveSiteModels 1');
    expect(out.toString(), contains('Brands and models on offer: 1'));
  });

  test(
    'a clean full import removes, counting rejected bikes as seen',
    () async {
      final store = _Store();
      await importBatch(
        _batch(),
        catalog,
        store: store,
        full: true,
        out: StringBuffer(),
      );

      expect(store.calls.last, 'markRemoved');
      expect(store.removedSeen, unorderedEquals(['a', 'b', 'c']));
      expect(store.removedForced, isFalse);
    },
  );

  test(
    'the run report gets what an import and the end of the run did',
    () async {
      final report = RunReport();
      await importBatch(
        _batch(issues: [const ParseIssue(3, 'bad JSON')]),
        catalog,
        store: _Store(),
        full: true,
        force: true,
        report: report,
        out: StringBuffer(),
      );
      expect(report.sites.keys, ['olx']);
      expect(report.sites['olx']!.issues, [
        (text: '#3: bad JSON', kind: IssueKind.other),
      ]);
      expect(report.counts, {'new': 2, 'price_changes': 0, 'removed': 0});
      expect(report.finished, isFalse);

      await finishRun(_Store(), _Pushes(), report: report, out: StringBuffer());
      expect(report.counts['alerts'], 4);
      expect(report.scoringMs, isNotNull);
      expect(report.finished, isTrue);
      // Each database step's time (N.118), per site and for the end.
      expect(
        report.steps['olx']!.keys,
        containsAll(['save', 'seen', 'removal']),
      );
      expect(report.steps['all']!.keys, [
        'duplicates',
        'scores',
        'alerts',
        'notifications',
        'visits',
        'bought',
        'recalls',
        'bike_reminders',
      ]);
      expect(
        report.steps['all']!.values,
        everyElement(greaterThanOrEqualTo(0)),
      );

      // A dry run still reports what it read, and counts nothing.
      final dry = RunReport();
      await importBatch(
        _batch(),
        catalog,
        store: null,
        report: dry,
        out: StringBuffer(),
      );
      expect(dry.sites.keys, ['olx']);
      expect(dry.counts, isEmpty);
    },
  );

  test('an input with unreadable records removes nothing', () async {
    final store = _Store();
    final out = StringBuffer();
    final cleanInput = await importBatch(
      _batch(issues: [const ParseIssue(3, 'bad JSON')]),
      catalog,
      store: store,
      full: true,
      out: out,
    );

    expect(cleanInput, isFalse);
    expect(store.calls.first, 'save 2');
    expect(store.calls, contains('markSeen a,b'));
    expect(store.calls, isNot(contains('markRemoved')));
    expect(out.toString(), contains('Removal skipped'));
    expect(out.toString(), contains('Read issue: '));
  });

  test(
    'read issues fail the input without blocking a trusted search',
    () async {
      const a = 'https://www.olx.pt/a', b = 'https://www.olx.pt/b';
      final store = _Store();
      final cleanInput = await importBatch(
        SourceBatch(
          'olx',
          const [ParseIssue(3, 'bad JSON', search: b)],
          [MappedRecord('a', Mapped(testListing('a')), search: a)],
          manifest: const SearchManifest(
            planned: [a, b],
            files: {'a.html': a, 'b.html': b},
            pages: {a: 1, b: 1},
          ),
        ),
        catalog,
        store: store,
        full: true,
        out: StringBuffer(),
      );

      expect(cleanInput, isFalse);
      expect(store.calls.first, 'save 1');
      expect(store.calls.last, 'markRemoved');
      expect(store.removedSeen, ['a']);
      expect(store.removedSearches, [a]);
      expect(store.removedIncludeUnkeyed, isFalse);
    },
  );

  test('--force removes even then', () async {
    final store = _Store();
    final cleanInput = await importBatch(
      _batch(issues: [const ParseIssue(3, 'bad JSON')]),
      catalog,
      store: store,
      full: true,
      force: true,
      out: StringBuffer(),
    );

    expect(cleanInput, isFalse);
    expect(store.calls.last, 'markRemoved');
    expect(store.removedForced, isTrue);
    expect(store.removedSeen, unorderedEquals(['a', 'b', 'c']));
  });

  test('a full import logs each step in the words the report reads', () async {
    final out = StringBuffer();
    await importBatch(_batch(), catalog, store: _Store(), full: true, out: out);

    expect(out.toString().split('\n'), [
      'Source: olx',
      'Catalog: 0 model(s)',
      'Read 3 record(s), 0 read issue(s).',
      '  - unmatched "Yamaha MT-07" · - · 7000.0 EUR · a',
      '  - unmatched "Yamaha MT-07" · - · 7000.0 EUR · b',
      '  ! old: year 2015 too old',
      'Mapped 2, rejected 1.',
      'Stored 2 new, 0 already stored, 0 duplicate(s) in the input.',
      'Seen 2 listing(s).',
      'Price changes: 0',
      'Site-reported price cuts updated: 0',
      'Removed: 0',
      '',
    ]);
  });

  test('read issues count among the records read', () async {
    final out = StringBuffer();
    await importBatch(
      _batch(issues: [const ParseIssue(3, 'bad JSON')]),
      catalog,
      store: null,
      out: out,
    );

    expect(out.toString(), contains('Read 4 record(s), 1 read issue(s).\n'));
  });

  test('a removal by search says which listings it leaves alone', () async {
    const a = 'https://www.olx.pt/a', b = 'https://www.olx.pt/b';
    final out = StringBuffer();
    await importBatch(
      SourceBatch(
        'olx',
        const [ParseIssue(3, 'bad JSON', search: b)],
        [MappedRecord('a', Mapped(testListing('a')), search: a)],
        manifest: const SearchManifest(
          planned: [a, b],
          files: {'a.html': a, 'b.html': b},
          pages: {a: 1, b: 1},
        ),
      ),
      catalog,
      store: _Store(),
      full: true,
      out: out,
    );

    expect(
      out.toString(),
      contains(
        'Removal covers 1 search(es) read in full (listings not yet tied '
        'to a search are left alone).\nRemoved: 0\n',
      ),
    );
  });

  group('finishRun', () {
    const answer = BikeValueAnswer(
      id: 'r1',
      userId: 'u1',
      brand: 'Yamaha',
      model: 'MT-07',
      year: 2021,
      comparableCount: 8,
      fairPrice: 6500,
    );

    test('logs duplicates, scores, alerts and what was sent', () async {
      final out = StringBuffer();
      await finishRun(_Store(), _Pushes(), out: out);
      final lines = out.toString().split('\n');

      expect(lines[0], 'Duplicates flagged: 3');
      expect(
        lines[1],
        matches(RegExp(r'^Scored 12 listing\(s\) in \d+ ms\.$')),
      );
      expect(lines[2], 'Alerts created: 4');
      expect(
        lines[3],
        'Web Push not available, alerts kept for the next run: '
        'Bad state: no keys',
      );
      expect(lines.sublist(4), ['Notifications sent: 0 (0 to devices)', '']);
    });

    test(
      'says how many bike values were answered, only when some were',
      () async {
        final started = DateTime.utc(2026, 11, 1, 8);
        final answered = StringBuffer();
        await finishRun(
          _Store(),
          _Pushes(answers: const [answer, answer]),
          startedAt: started,
          out: answered,
        );
        final none = StringBuffer();
        await finishRun(_Store(), _Pushes(), startedAt: started, out: none);

        expect(
          answered.toString(),
          endsWith('Bike values answered: 2 (0 to devices)\n'),
        );
        expect(none.toString(), isNot(contains('Bike values answered')));
      },
    );

    test(
      'logs what Safety Gate gave; its failures never stop the run',
      () async {
        final read = StringBuffer();
        await finishRun(
          _Store(),
          _Pushes(),
          out: read,
          readRecalls: () async => const SafetyGateRead(
            requests: 3,
            reports: 2,
            recalls: 1,
            problem: 'HTTP 503 for x',
          ),
        );
        final failed = StringBuffer();
        await finishRun(
          _Store(),
          _Pushes(),
          out: failed,
          readRecalls: () async => throw Exception('database gone'),
        );
        final nothing = StringBuffer();
        await finishRun(
          _Store(),
          _Pushes(),
          out: nothing,
          readRecalls: () async =>
              const SafetyGateRead(requests: 0, reports: 0, recalls: 0),
        );

        expect(
          read.toString(),
          contains(
            'Safety Gate: 2 report(s) read, 1 recall(s), 3 request(s)\n'
            'Safety Gate: HTTP 503 for x\n',
          ),
        );
        expect(
          failed.toString(),
          contains('Safety Gate not read: Exception: database gone\n'),
        );
        expect(nothing.toString(), isNot(contains('Safety Gate')));
      },
    );
  });
}
