import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/listings_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_detail_cache.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_detail_state.dart';

import 'helpers/session_fixture.dart';

const _id = '123e4567-e89b-12d3-a456-426614174000';

const _listing = Listing(
  id: _id,
  source: 'olx',
  url: 'https://www.olx.pt/d/anuncio/1.html',
  brand: 'Yamaha',
  model: 'MT-07',
  status: ListingStatus.active,
  sellerType: SellerType.private,
  images: [],
);

class _Repository implements ListingsRepository {
  _Repository({this.listing, this.fails = false});

  Listing? listing;
  bool fails;
  final asked = <String>[];

  /// When set, the answer waits for it.
  Completer<void>? wait;

  @override
  Future<Listing?> getListingById(String id) async {
    asked.add(id);
    await wait?.future;
    if (fails) throw Exception('network');
    return listing;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a known listing is loaded', () async {
    final cubit = ListingDetailCubit(_Repository(listing: _listing));
    await cubit.load(_id);
    expect(cubit.state.status, ListingDetailStatus.success);
    expect(cubit.state.listing, _listing);
  });

  test('an id that is not a UUID is not found, without asking', () async {
    final repository = _Repository(listing: _listing);
    final cubit = ListingDetailCubit(repository);
    await cubit.load('not-an-id');
    expect(cubit.state.status, ListingDetailStatus.notFound);
    expect(repository.asked, isEmpty);
  });

  test('a UUID with no listing is not found', () async {
    final cubit = ListingDetailCubit(_Repository());
    await cubit.load(_id);
    expect(cubit.state.status, ListingDetailStatus.notFound);
    expect(cubit.state.listing, isNull);
  });

  test('a failed load is a failure, and loading again recovers', () async {
    final cubit = ListingDetailCubit(_Repository(fails: true));
    await cubit.load(_id);
    expect(cubit.state.status, ListingDetailStatus.failure);

    final retry = ListingDetailCubit(_Repository(listing: _listing));
    await retry.load(_id);
    expect(retry.state.status, ListingDetailStatus.success);
  });

  group('ads opened lately (N.201)', () {
    late SessionFixture session;
    late ListingDetailCache cache;

    setUp(() {
      session = SessionFixture();
      cache = ListingDetailCache(session.cubit);
      addTearDown(cache.close);
    });

    test('one opened again shows at once, then its fresh copy', () async {
      final repository = _Repository(listing: _listing);
      await ListingDetailCubit(repository, cache).load(_id);

      const fresher = Listing(
        id: _id,
        source: 'olx',
        url: 'https://www.olx.pt/d/anuncio/1.html',
        brand: 'Yamaha',
        model: 'MT-07',
        status: ListingStatus.priceChanged,
        sellerType: SellerType.private,
        images: [],
      );
      repository
        ..listing = fresher
        ..wait = Completer<void>();
      final again = ListingDetailCubit(repository, cache);
      final loading = again.load(_id);
      expect(again.state.status, ListingDetailStatus.success);
      expect(again.state.listing, _listing);

      repository.wait!.complete();
      await loading;
      expect(again.state.listing, fresher);
      expect(cache[_id], fresher);
    });

    test('a failure keeps the copy on screen', () async {
      final repository = _Repository(listing: _listing);
      await ListingDetailCubit(repository, cache).load(_id);
      repository.fails = true;

      final again = ListingDetailCubit(repository, cache);
      await again.load(_id);
      expect(again.state.status, ListingDetailStatus.success);
      expect(again.state.listing, _listing);
    });

    test('an ad that is gone is forgotten', () async {
      final repository = _Repository(listing: _listing);
      await ListingDetailCubit(repository, cache).load(_id);
      repository.listing = null;

      final again = ListingDetailCubit(repository, cache);
      await again.load(_id);
      expect(again.state.status, ListingDetailStatus.notFound);
      expect(cache[_id], isNull);
    });

    test('keeps the most recently opened, up to its size', () {
      final small = ListingDetailCache(session.cubit, capacity: 2);
      addTearDown(small.close);
      Listing ad(String id) => Listing(
        id: id,
        source: 'olx',
        url: 'https://www.olx.pt/d/anuncio/$id.html',
        brand: 'Yamaha',
        model: 'MT-07',
        status: ListingStatus.active,
        sellerType: SellerType.private,
        images: const [],
      );
      small
        ..put(ad('a'))
        ..put(ad('b'));
      expect(small['a'], isNotNull); // now the most recent
      small.put(ad('c'));
      expect(small['b'], isNull);
      expect(small['a'], isNotNull);
      expect(small['c'], isNotNull);
    });

    test('another account starts empty', () async {
      cache.put(_listing);
      await session.changeAccount('other');
      expect(cache[_id], isNull);
    });
  });
}
