import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/listings/data/repositories/preferences_saved_first_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_sort.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _row(String id) => {
  'id': id,
  'source': 'olx',
  'url': 'https://www.olx.pt/d/anuncio/$id.html',
  'brand': 'Yamaha',
  'model': 'MT-07',
  'seller_type': 'private',
  'status': 'active',
  'first_seen_at': '2026-12-01T10:00:00Z',
  'last_seen_at': '2026-12-02T10:00:00Z',
};

const _model = {'id': 'm1', 'brand': 'Yamaha', 'model': 'MT-07'};

/// The list kept on the device (N.201).
void main() {
  late PreferencesSavedFirstPage saved;
  late SharedPreferences preferences;
  final now = DateTime.utc(2026, 12, 4, 9, 30);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    saved = PreferencesSavedFirstPage(preferences, now: () => now);
  });

  test('gives back the page and models, with when they were saved', () async {
    await saved.saveListings(
      account: 'owner',
      sort: ListingSort.dealScoreDesc,
      rows: [_row('a'), _row('b')],
    );
    await saved.saveMotorcycles(account: 'owner', rows: [_model]);

    final page = await saved.read(
      account: 'owner',
      sort: ListingSort.dealScoreDesc,
    );

    expect(page!.listings.map((l) => l.id), ['a', 'b']);
    expect(page.motorcycles.single.id, 'm1');
    expect(page.savedAt, now);
  });

  test('only for the account and order it was asked for', () async {
    await saved.saveListings(
      account: 'owner',
      sort: ListingSort.dealScoreDesc,
      rows: [_row('a')],
    );

    expect(
      await saved.read(account: 'other', sort: ListingSort.dealScoreDesc),
      isNull,
    );
    expect(
      await saved.read(account: null, sort: ListingSort.dealScoreDesc),
      isNull,
    );
    expect(
      await saved.read(account: 'owner', sort: ListingSort.newest),
      isNull,
    );
  });

  test("another account's models are left out", () async {
    await saved.saveListings(
      account: null,
      sort: ListingSort.dealScoreDesc,
      rows: [_row('a')],
    );
    await saved.saveMotorcycles(account: 'owner', rows: [_model]);

    final page = await saved.read(
      account: null,
      sort: ListingSort.dealScoreDesc,
    );
    expect(page!.listings, hasLength(1));
    expect(page.motorcycles, isEmpty);
  });

  test('nothing saved, an empty page or a damaged one is none', () async {
    expect(
      await saved.read(account: null, sort: ListingSort.dealScoreDesc),
      isNull,
    );
    await saved.saveListings(
      account: null,
      sort: ListingSort.dealScoreDesc,
      rows: const [],
    );
    expect(
      await saved.read(account: null, sort: ListingSort.dealScoreDesc),
      isNull,
    );
    await preferences.setString(PreferencesSavedFirstPage.listingsKey, '{');
    expect(
      await saved.read(account: null, sort: ListingSort.dealScoreDesc),
      isNull,
    );
  });

  test(
    "keeps index.html's early page, and ignores an unreadable one",
    () async {
      await saved.saveEarly('not json', sort: ListingSort.dealScoreDesc);
      await saved.saveEarly(null, sort: ListingSort.dealScoreDesc);
      expect(preferences.getKeys(), isEmpty);

      await saved.saveEarly(
        jsonEncode({
          'user': 'owner',
          'listings': [_row('a')],
          'motorcycles': [_model],
        }),
        sort: ListingSort.dealScoreDesc,
      );

      final page = await saved.read(
        account: 'owner',
        sort: ListingSort.dealScoreDesc,
      );
      expect(page!.listings.single.id, 'a');
      expect(page.motorcycles.single.id, 'm1');
    },
  );
}
