/// A listing's fields as a site gives them, before the shared checks
/// (ManualMapper) that both sites' mappers start from.
class const ManualRawListing({
  required final String url,
  required final String brand,
  required final String model,
  required final num priceEur,
  final String? variant,
  final int? year,
  final int? mileageKm,
  final String? sellerType,
  final String? sellerName,
  final String? location,
  final String? description,
  final List<String> images = const [],
});
