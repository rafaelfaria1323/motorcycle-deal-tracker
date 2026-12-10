import 'package:equatable/equatable.dart';

/// Live ads that no catalog model recognised, grouped by their first words
/// (`unmatched_titles`, N.231): the site's model or an OLX ad's title,
/// lowercase, without the brand ("mt 7 abs").
class const UnmatchedTitle({
  required final String brand,
  required final String title,
  required final int ads,

  /// The full words of the group's latest ad, as the seller wrote them.
  final String? example,
}) extends Equatable {
  factory UnmatchedTitle.fromJson(Map<String, dynamic> json) => UnmatchedTitle(
    brand: json['brand'] as String,
    title: json['title'] as String,
    ads: (json['ads'] as num).toInt(),
    example: json['example'] as String?,
  );

  @override
  List<Object?> get props => [brand, title, ads, example];
}
