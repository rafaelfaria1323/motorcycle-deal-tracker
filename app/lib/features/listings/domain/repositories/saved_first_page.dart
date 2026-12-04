import '../entities/first_page.dart';
import '../entities/listing_sort.dart';

/// The last first page of Ofertas' unfiltered list and the model list,
/// kept on the device (N.201): shown when the app opens without a
/// connection, or while a slow one answers, until the database's own.
abstract interface class SavedFirstPage {
  /// The page last saved for [account] (null: no account) in [sort]'s
  /// order, with [FirstPage.savedAt]; null when there is none.
  Future<FirstPage?> read({
    required String? account,
    required ListingSort sort,
  });
}
