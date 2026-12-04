import 'listing.dart';
import 'motorcycle_option.dart';

/// The first page of the Ofertas list (default filters and order) with the
/// model list, asked for by `web/index.html` before the app started, or
/// the one saved on the device ([savedAt], N.201).
class const FirstPage({
  required final List<Listing> listings,
  required final List<MotorcycleOption> motorcycles,

  /// When the database answered it; null for one just asked.
  final DateTime? savedAt,
});
