import '../../normalized/normalized_listing.dart';
import '../../normalized/normalizers.dart';
import '../json_blob.dart';
import '../json_values.dart';
import '../site_model.dart';
import '../saved_pages.dart';
import '../source_adapter.dart';
import 'olx_raw_listing.dart';

/// One parsed OLX search results page.
class const OlxSearchPage({
  /// What was searched (category and filters, without the page), so the
  /// pages of one search can be put together.
  required final String search,
  required final int pageNumber,
  required final int totalPages,

  /// How many listings the whole search has, according to the site.
  required final int total,
  required final List<OlxRawListing> records,

  /// Results on the page that could not be read.
  required final List<String> problems,

  /// The models OLX offers for the page's brand.
  final List<SiteModel> models = const [],

  /// The oldest date among the page's ads that aren't top ads of when each
  /// was published or last renewed (the later of the two): sorted newest
  /// first ([newestFirst]), the pages after it hold only older ones.
  final DateTime? oldestOrganic,
});

/// Reads OLX search results pages (saved by a run's fetcher or by hand) out of
/// a folder. Results carry the full description, so no listing pages are
/// needed. A search spans several pages; it counts as complete only when
/// all of them are in the folder.
class OlxSearchAdapter(
  final String directory, {

  /// Older pages are reported, so a removal run is never based on them.
  final Duration maxAge = const Duration(hours: 48),
}) implements SourceAdapter<OlxRawListing> {
  static const sourceId = 'olx';

  @override
  String get source => sourceId;

  @override
  Future<ParseResult<OlxRawListing>> read() {
    final pagesBySearch = <String, Set<int>>{};
    final totalPages = <String, int>{};
    final firstFile = <String, int>{};
    final manifestSearch = <String, String?>{};

    return readSavedSearchPages<OlxRawListing, OlxSearchPage>(
      directory,
      maxAge,
      parse: parseSearchPage,
      parts: (page) => SearchPageParts(
        records: page.records,
        problems: page.problems,
        models: page.models,
      ),
      // Per search: the manifest's (OLX's own address for a page can differ
      // from the one asked for), or the page's own without a manifest.
      onPage: (page, i, name, search) {
        final key = search ?? page.search;
        (pagesBySearch[key] ??= {}).add(page.pageNumber);
        totalPages[key] = page.totalPages;
        firstFile.putIfAbsent(key, () => i);
        manifestSearch.putIfAbsent(key, () => search);
      },
      finish: (newestOnly, withoutResults) => [
        for (final MapEntry(key: search, value: pages) in pagesBySearch.entries)
          if (pages.length < totalPages[search]! &&
              !newestOnly.contains(manifestSearch[search]))
            if (pages.length + (withoutResults[manifestSearch[search]] ?? 0) >=
                totalPages[search]!)
              // Every page was saved, the missing ones without their
              // results: the same passing problem as those pages.
              ParseIssue(
                firstFile[search]!,
                '$search: ${pages.length} of ${totalPages[search]} page(s) '
                'with results, the others $notResultsPageMessage',
                search: manifestSearch[search],
                kind: .notResultsPage,
              )
            else
              ParseIssue(
                firstFile[search]!,
                '$search: ${pages.length} of ${totalPages[search]} page(s) '
                'saved (the others were not read)',
                search: manifestSearch[search],
                kind: .pagesUnread,
              ),
      ],
    );
  }

  /// [search] sorted newest first (the sort menu's "Mais recente"), for a
  /// light run that reads only the pages with ads new or renewed since.
  static Uri newestFirst(Uri search) => search.replace(
    queryParameters: {
      ...search.queryParameters,
      'search[order]': 'created_at:desc',
    },
  );

  /// The address of page [page] of a search (the first page has none).
  static Uri pageUrl(Uri search, int page) => search.replace(
    queryParameters: {...search.queryParameters, 'page': '$page'},
  );

  static final _state = RegExp(
    r'window\.__PRERENDERED_STATE__\s*=\s*("(?:[^"\\]|\\.)*")',
  );

  /// Pure parsing step, so it can be tested without files.
  /// Throws [FormatException] when the page is not a search results page.
  OlxSearchPage parseSearchPage(String html) {
    final state = extractJsonBlob(
      html,
      _state,
      '__PRERENDERED_STATE__',
      quoted: true,
    );

    final listing = asMap(asMap(asMap(state)?['listing'])?['listing']);
    final ads = listing?['ads'];
    if (listing == null || ads is! List) {
      // What the page held instead, to tell a changed page from an empty one.
      final keys = (asMap(asMap(state)?['listing']) ?? asMap(state))?.keys;
      throw FormatException(
        keys == null
            ? notResultsPageMessage
            : '$notResultsPageMessage (it holds: ${keys.take(8).join(', ')})',
      );
    }

    final request = asMap(listing['requestParams']);
    final categoryPath = '${request?['categoryPath'] ?? ''}';
    final filters = asMap(request?['params']) ?? const {};
    final search = [
      categoryPath,
      for (final key in filters.keys.toList()..sort())
        if (key != 'page') '$key=${filters[key]}',
    ].join(' ');

    final brand = categoryPath.split('/').length > 2
        ? categoryPath.split('/').last
        : null;

    final records = <OlxRawListing>[];
    final problems = <String>[];
    final organic = <DateTime?>[];
    for (final ad in ads) {
      try {
        final map = asMap(ad);
        if (map == null) throw const FormatException('a result is not an ad');
        records.add(_fromAd(map, brand));
        // Top ads stay at the top whatever the order.
        if (map['isPromoted'] != true) {
          organic.add(
            laterOf(asTime(map['createdTime']), asTime(map['lastRefreshTime'])),
          );
        }
      } on FormatException catch (e) {
        problems.add(e.message);
      }
    }

    return OlxSearchPage(
      search: search,
      pageNumber: asInt(listing['pageNumber']) ?? 0,
      totalPages: asInt(listing['totalPages']) ?? 1,
      total: asInt(listing['totalElements']) ?? ads.length,
      records: records,
      problems: problems,
      models: olxSiteModels(listing, brand),
      oldestOrganic: earliestOf(organic),
    );
  }
}

OlxRawListing _fromAd(Map<String, dynamic> ad, String? brand) {
  final id = ad['id']?.toString();
  final url = ad['url'];
  if (id == null || id.isEmpty || url is! String) {
    throw const FormatException('a result has no id or url');
  }

  final params = <String, Map<String, dynamic>>{};
  final list = ad['params'];
  if (list is List) {
    for (final p in list) {
      final map = asMap(p);
      final key = map?['key'];
      if (key is String) params[key] = map!;
    }
  }
  String? value(String key) => params[key]?['value']?.toString();
  String? normalized(String key) => params[key]?['normalizedValue']?.toString();

  // Trade-only and "price on request" ads have no price; the mapper
  // rejects them, but they are still live listings.
  final regular = asMap(asMap(ad['price'])?['regularPrice']);
  final price = regular?['value'];

  final user = asMap(ad['user']);
  final company = '${user?['company_name'] ?? ''}'.trim();
  final userName = '${user?['name'] ?? ''}'.trim();
  // Some business accounts are named "Particular": they are private sellers.
  final isBusiness =
      ad['isBusiness'] == true &&
      parseSellerType(company.isNotEmpty ? company : userName) !=
          SellerType.private;

  final location = asMap(ad['location']);
  final city = location?['cityName'];
  final region = location?['regionName'];

  final partner = '${asMap(ad['partner'])?['code'] ?? ''}';
  final external = ad['externalUrl'];
  final photos = ad['photos'];

  return OlxRawListing(
    id: id,
    url: url,
    status: '${ad['status']}',
    title: '${ad['title'] ?? ''}',
    price: price is num ? price : null,
    currency: '${regular?['currencyCode']}',
    categoryBrand: brand,
    model: value('modelo'),
    year: int.tryParse(normalized('year') ?? ''),
    mileageKm: int.tryParse(normalized('quilometros') ?? ''),
    isBusiness: isBusiness,
    businessName: !isBusiness
        ? null
        : company.isNotEmpty
        ? company
        : (userName.isEmpty ? null : userName),
    location: city is String && city.isNotEmpty
        ? city
        : (region is String && region.isNotEmpty ? region : null),
    description: cleanDescription(ad['description']),
    partner: partner.isEmpty ? null : partner,
    externalUrl: external is String && external.isNotEmpty ? external : null,
    images: [
      if (photos is List)
        for (final p in photos.take(maxImages))
          if (p is String) p,
    ],
    createdAt: asTime(ad['createdTime']),
    refreshedAt: asTime(ad['lastRefreshTime']),
  );
}
