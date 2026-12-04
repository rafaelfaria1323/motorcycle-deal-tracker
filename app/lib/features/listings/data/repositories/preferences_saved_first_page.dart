import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/first_page.dart';
import '../../domain/entities/listing_sort.dart';
import '../../domain/repositories/saved_first_page.dart';
import '../models/first_page_model.dart';

/// [SavedFirstPage] on the device (N.201): the rows the database last
/// returned for Ofertas' first unfiltered page and for the model list,
/// each with the account it was asked for (only that account reads it
/// back) and the page also with its order and time. Market data and the
/// account's own computed columns, as on screen; never sent anywhere.
class PreferencesSavedFirstPage(
  final SharedPreferences _preferences, {
  final DateTime Function() now = DateTime.now,
}) implements SavedFirstPage {
  static const listingsKey = 'saved_first_page.listings';
  static const motorcyclesKey = 'saved_first_page.motorcycles';

  /// Keeps [rows], the first page in [sort]'s order asked for [account].
  Future<void> saveListings({
    required String? account,
    required ListingSort sort,
    required List<Map<String, dynamic>> rows,
  }) => _write(listingsKey, {
    'user': account,
    'sort': sort.name,
    'saved_at': now().toUtc().toIso8601String(),
    'listings': rows,
  });

  /// Keeps [rows], the model list asked for [account].
  Future<void> saveMotorcycles({
    required String? account,
    required List<Map<String, dynamic>> rows,
  }) => _write(motorcyclesKey, {'user': account, 'motorcycles': rows});

  /// Keeps `index.html`'s answer (N.100), asked in [sort]'s order (the
  /// list's default), as if the app had asked; ignored when unreadable.
  Future<void> saveEarly(String? text, {required ListingSort sort}) async {
    if (text == null) return;
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      final account = json['user'] as String?;
      await saveListings(
        account: account,
        sort: sort,
        rows: [...(json['listings'] as List).cast<Map<String, dynamic>>()],
      );
      await saveMotorcycles(
        account: account,
        rows: [...(json['motorcycles'] as List).cast<Map<String, dynamic>>()],
      );
    } on Object {
      return;
    }
  }

  Future<void> _write(String key, Map<String, Object?> value) async {
    try {
      await _preferences.setString(key, jsonEncode(value));
    } on Object {
      // A full or refused storage: the app works as before without it.
    }
  }

  @override
  Future<FirstPage?> read({
    required String? account,
    required ListingSort sort,
  }) async {
    try {
      final listings = _json(listingsKey);
      final motorcycles = _json(motorcyclesKey);
      if (listings == null || listings['sort'] != sort.name) return null;
      final page = firstPageFromJson(
        jsonEncode({
          'user': listings['user'],
          'listings': listings['listings'],
          // The model list only when it is the same account's.
          'motorcycles':
              motorcycles != null && motorcycles['user'] == listings['user']
              ? motorcycles['motorcycles']
              : const <Object?>[],
        }),
        account: account,
      );
      if (page == null || page.listings.isEmpty) return null;
      return FirstPage(
        listings: page.listings,
        motorcycles: page.motorcycles,
        savedAt: DateTime.parse(listings['saved_at'] as String),
      );
    } on Object {
      return null;
    }
  }

  Map<String, dynamic>? _json(String key) {
    final text = _preferences.getString(key);
    return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
  }
}
