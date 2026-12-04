import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/listings_repository.dart';
import 'listing_detail_cache.dart';
import 'listing_detail_state.dart';

class ListingDetailCubit extends Cubit<ListingDetailState> {
  ListingDetailCubit(this._repository, [this._cache])
    : super(const ListingDetailState());

  final ListingsRepository _repository;

  /// The ads opened lately (N.201): one of them shows at once, then its
  /// fresh copy replaces it; a failure keeps it on screen.
  final ListingDetailCache? _cache;

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  Future<void> load(String id) async {
    if (!_uuid.hasMatch(id)) {
      emit(const ListingDetailState(status: ListingDetailStatus.notFound));
      return;
    }

    final cached = _cache?[id];
    emit(
      cached == null
          ? const ListingDetailState()
          : ListingDetailState(
              status: ListingDetailStatus.success,
              listing: cached,
            ),
    );
    try {
      final listing = await _repository.getListingById(id);
      if (isClosed) return;
      if (listing == null) {
        _cache?.remove(id);
      } else {
        _cache?.put(listing);
      }
      emit(
        listing == null
            ? const ListingDetailState(status: ListingDetailStatus.notFound)
            : ListingDetailState(
                status: ListingDetailStatus.success,
                listing: listing,
              ),
      );
    } catch (_) {
      if (isClosed || cached != null) return;
      emit(const ListingDetailState(status: ListingDetailStatus.failure));
    }
  }
}
