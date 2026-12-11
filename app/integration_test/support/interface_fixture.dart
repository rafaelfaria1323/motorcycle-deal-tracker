import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motorcycle_deal_tracker/app/di/injection.dart';
import 'package:motorcycle_deal_tracker/app/router/app_routes.dart';
import 'package:motorcycle_deal_tracker/app/shell/app_shell.dart';
import 'package:motorcycle_deal_tracker/app/theme/app_theme.dart';
import 'package:motorcycle_deal_tracker/core/auth/session_cubit.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/accuracy/domain/estimate_accuracy.dart';
import 'package:motorcycle_deal_tracker/features/accuracy/domain/estimate_accuracy_repository.dart';
import 'package:motorcycle_deal_tracker/features/accuracy/presentation/accuracy_page.dart';
import 'package:motorcycle_deal_tracker/features/alerts/domain/entities/listing_alert.dart';
import 'package:motorcycle_deal_tracker/features/alerts/domain/repositories/alerts_repository.dart';
import 'package:motorcycle_deal_tracker/features/alerts/presentation/cubit/alerts_cubit.dart';
import 'package:motorcycle_deal_tracker/features/alerts/presentation/pages/alerts_page.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/api_usage_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/photo_hint_report_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/unmatched_titles_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/app_errors_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/app_error.dart';
import 'package:motorcycle_deal_tracker/core/errors/app_error_report.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/unmatched_title.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/collector_runs_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/database_usage_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/github_token_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/data/source_quality_repository.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/api_usage.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/photo_hint_report.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/collector_run.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/database_usage.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/github_token.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/source_quality.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/collection_status_page.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/collector_status_cubit.dart';
import 'package:motorcycle_deal_tracker/features/compare/presentation/compare_text.dart';
import 'package:motorcycle_deal_tracker/features/compare/presentation/cubit/compare_cubit.dart';
import 'package:motorcycle_deal_tracker/features/compare/presentation/pages/compare_page.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/entities/favourite.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/entities/favourite_share.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/repositories/favourite_shares_repository.dart';
import 'package:motorcycle_deal_tracker/features/favourites/domain/repositories/favourites_repository.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/cubit/favourites_cubit.dart';
import 'package:motorcycle_deal_tracker/features/favourites/presentation/pages/favourites_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/first_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/catalog_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/first_minute_store.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/first_minute_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_card_preferences.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_filters.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/listing_sort.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/motorcycle_option.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/price_point.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/listing_card_preferences_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/listings_repository.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/repositories/saved_first_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_card_preferences_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/cubit/listings_cubit.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/pages/dashboard_page.dart';
import 'package:motorcycle_deal_tracker/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:motorcycle_deal_tracker/features/saved_searches/domain/entities/saved_search.dart';
import 'package:motorcycle_deal_tracker/features/saved_searches/domain/repositories/saved_searches_repository.dart';
import 'package:motorcycle_deal_tracker/features/saved_searches/presentation/cubit/saved_searches_cubit.dart';
import 'package:motorcycle_deal_tracker/features/saved_searches/presentation/pages/saved_searches_page.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/accounts_repository.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/home_repository.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/language_repository.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/notification_kind.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/place.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/push_repository.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/quiet_hours.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/home_place_cubit.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/language_cubit.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/more_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'language_fixture.dart';

Future<void> loadInterfaceFonts() async {
  final body = FontLoader(AppTheme.bodyFont);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    body.addFont(rootBundle.load('assets/fonts/Barlow-$weight.ttf'));
  }
  final display = FontLoader(AppTheme.displayFont)
    ..addFont(rootBundle.load('assets/fonts/BarlowSemiCondensed-Bold.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([body.load(), display.load(), icons.load()]);
}

/// The [index]th listing of the fixture. [detail]: as the ad's page loads
/// it, with the model's engine size and the market position its summary
/// shows (lists load the position too, but the cards' tests choose it).
/// [status] and [motorcycleId]: a gone ad of a catalog model (N.84).
Listing interfaceListing(
  int index, {
  bool detail = false,
  ListingStatus status = ListingStatus.active,
  String? motorcycleId,
}) => Listing(
  id: '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}',
  source: index.isEven ? 'standvirtual' : 'olx',
  url: 'https://www.olx.pt/d/anuncio/test-$index.html',
  brand: index.isEven ? 'Yamaha' : 'Honda',
  model: index.isEven ? 'MT-07' : 'CB650R',
  motorcycleId: motorcycleId,
  status: status,
  sellerType: SellerType.private,
  images: const [],
  year: 2023,
  mileage: 12000 + index * 1000,
  price: 6400 + index * 100.0,
  initialPrice: 6800 + index * 100.0,
  dealScore: 92 - index,
  riskScore: 10,
  firstSeenAt: DateTime.utc(2026, 10, 23),
  publishedAt: DateTime.utc(2026, 10, 9),
  siteRefreshedAt: DateTime.utc(2026, 10, 24),
  registrations: 1,
  serviceBook: true,
  origin: 'national',
  colour: 'blue',
  warrantyUntil: DateTime.utc(2027, 3, 1),
  location: 'Matosinhos',
  distanceKm: 8,
  myColour: index == 0,
  engineCc: detail ? 690 : null,
  marketPosition: detail ? 11.4 : null,
  description: List.filled(
    20,
    'Mota de garagem, com as revisões em dia e as peças de origem.',
  ).join(' '),
);

class InterfaceFixture {
  InterfaceFixture({
    int total = 6,
    bool emptySearches = false,
    this.signedIn = false,
    this.admin = false,
    this.latestRun,
    this.language = AppLanguage.portuguese,
    this.userChanges = const Stream.empty(),

    /// Ask the first minute's questions on Ofertas (N.194); off for every
    /// other test, as for an account that answered them.
    bool firstMinute = false,

    /// The list saved on the device (N.201), shown when the database
    /// fails; none by default.
    this.savedPage,
  }) : firstMinuteStore = InterfaceFirstMinute(settled: !firstMinute),
       repository = InterfaceListings(total),
       searchesRepository = InterfaceSearches(empty: emptySearches);

  final InterfaceListings repository;
  final InterfaceSearches searchesRepository;
  final InterfaceFirstMinute firstMinuteStore;
  final bool signedIn;
  final bool admin;
  final FirstPage? savedPage;

  /// The last collection run, as the session may read it (none for an
  /// anonymous one).
  final CollectorRun? latestRun;
  final AppLanguage language;
  final Stream<User?> userChanges;
  late final session = SessionCubit(
    signedIn
        ? const SessionState(
            userId: 'interface-user',
            email: 'owner@example.pt',
            signedIn: true,
          )
        : const SessionState(),
    userChanges,
  );
  final cardPreferencesRepository = InterfaceCardPreferences();
  late final alertsRepository = InterfaceAlerts(searchesRepository);

  /// The listings' clock: tests move it to make the list old (F.7).
  DateTime now = DateTime.utc(2026, 10, 23, 12);
  late final listings = ListingsCubit(
    repository,
    session,
    now: () => now,
    saved: switch (savedPage) {
      final page? => InterfaceSavedPage(page),
      null => null,
    },
  );
  late final searches = SavedSearchesCubit(
    searchesRepository,
    repository,
    session,
  );
  late final alerts = AlertsCubit(alertsRepository, session);
  final favouritesRepository = InterfaceFavourites();
  late final favourites = FavouritesCubit(favouritesRepository, session);
  final shares = InterfaceShares();
  final compare = CompareCubit();
  late final languageRepository = LanguageFixture(device: language)
    ..accounts['interface-user'] = language
    ..cache['interface-user'] = language;
  late final languages = LanguageCubit(languageRepository, session);
  final home = InterfaceHome();
  final catalog = InterfaceCatalog();
  final appErrors = InterfaceAppErrors();
  late final firstMinute = FirstMinuteCubit(
    firstMinuteStore,
    InterfaceCatalog(),
    listings,
    session,
  );

  Future<void> initialize() async {
    await getIt.reset();
    getIt.registerSingleton<ListingsRepository>(repository);
    getIt.registerSingleton<ListingsCubit>(listings, dispose: (c) => c.close());
    getIt.registerSingleton<SavedSearchesCubit>(
      searches,
      dispose: (c) => c.close(),
    );
    getIt.registerSingleton<AlertsCubit>(alerts, dispose: (c) => c.close());
    getIt.registerSingleton<FavouritesCubit>(
      favourites,
      dispose: (c) => c.close(),
    );
    getIt.registerSingleton<FavouriteSharesRepository>(shares);
    getIt.registerSingleton<CompareCubit>(compare, dispose: (c) => c.close());
    getIt.registerSingleton<SessionCubit>(session, dispose: (c) => c.close());
    getIt.registerSingleton<LanguageRepository>(languageRepository);
    getIt.registerSingleton<LanguageCubit>(
      languages,
      dispose: (c) => c.close(),
    );
    getIt.registerSingleton<ListingCardPreferencesCubit>(
      ListingCardPreferencesCubit(cardPreferencesRepository, session),
      dispose: (c) => c.close(),
    );
    final runs = _Runs(latestRun);
    getIt.registerSingleton<CollectorRunsRepository>(runs);
    getIt.registerSingleton<CollectorStatusCubit>(
      CollectorStatusCubit(runs),
      dispose: (c) => c.close(),
    );
    getIt.registerSingleton<SourceQualityRepository>(_Quality());
    getIt.registerSingleton<GithubTokenRepository>(_Token());
    getIt.registerSingleton<DatabaseUsageRepository>(_Usage());
    getIt.registerSingleton<ApiUsageRepository>(_ApiUsage());
    getIt.registerSingleton<PhotoHintReportRepository>(_PhotoHints());
    getIt.registerSingleton<UnmatchedTitlesRepository>(_Unmatched());
    getIt.registerSingleton<AppErrorsRepository>(appErrors);
    getIt.registerSingleton<CatalogRepository>(catalog);
    getIt.registerSingleton<EstimateAccuracyRepository>(_Accuracy());
    getIt.registerSingleton<HomeRepository>(home);
    getIt.registerSingleton<HomePlaceCubit>(
      HomePlaceCubit(home, session),
      dispose: (c) => c.close(),
    );
    getIt.registerSingleton<PushRepository>(_Push());
    getIt.registerSingleton<AccountsRepository>(_Accounts(admin));
    getIt.registerSingleton<FirstMinuteCubit>(
      firstMinute,
      dispose: (c) => c.close(),
    );
    await Future.wait([
      listings.load(),
      firstMinute.load(),
      searches.load(),
      alerts.load(),
      favourites.load(),
    ]);
  }

  GoRouter router({String initialLocation = AppRoutes.deals}) => GoRouter(
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.deals,
                builder: (_, _) => BlocProvider.value(
                  value: listings,
                  child: const DashboardPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.favourites,
                builder: (_, _) => const FavouritesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.searches,
                builder: (_, _) => BlocProvider.value(
                  value: searches,
                  child: const SavedSearchesPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.alerts,
                builder: (_, _) => BlocProvider.value(
                  value: alerts,
                  child: const AlertsPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (_, _) => const MorePage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.collectionStatus,
        builder: (_, _) => const CollectionStatusPage(),
      ),
      GoRoute(
        path: AppRoutes.accuracy,
        builder: (_, _) => const AccuracyPage(),
      ),
      GoRoute(
        path: '/deals/:id',
        builder: (_, state) {
          final id = state.pathParameters['id']!;
          return BlocProvider(
            create: (_) => ListingDetailCubit(repository)..load(id),
            child: ListingDetailPage(
              listingId: id,
              keepSection: state.extra == AppRoutes.fromList,
              fromCheckAd: state.extra == AppRoutes.fromCheckAd,
            ),
          );
        },
      ),
      // "Avaliar um anúncio" needs the valuation's repositories: the tests
      // only follow the way in (N.195).
      GoRoute(
        path: AppRoutes.checkAd,
        builder: (_, _) => const Scaffold(body: Text(AppRoutes.checkAd)),
      ),
      GoRoute(
        path: AppRoutes.comparePath,
        builder: (_, state) =>
            ComparePage(ids: parseCompareIds(state.uri.queryParameters['ids'])),
      ),
    ],
  );
}

Widget interfaceApp(
  GoRouter router, {
  bool dark = false,
  double textScale = 1,
  LanguageCubit? languageCubit,
}) {
  Widget app(AppLanguage language) => MaterialApp.router(
    locale: language.locale,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appLocales,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    routerConfig: router,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
  );
  return languageCubit == null
      ? app(AppLanguage.portuguese)
      : BlocBuilder<LanguageCubit, LanguageState>(
          bloc: languageCubit,
          builder: (context, state) => app(state.language),
        );
}

/// The list kept on the device (N.201): [page] for every account.
class InterfaceSavedPage(final FirstPage page) implements SavedFirstPage {
  @override
  Future<FirstPage?> read({
    required String? account,
    required ListingSort sort,
  }) async => page;
}

class InterfaceListings implements ListingsRepository {
  InterfaceListings(this.total);

  final int total;
  bool fail = false;
  final offsets = <int>[];
  ListingSort? lastSort;

  /// What [countNewSince] answers: ads found since the list loaded.
  int newSince = 0;

  /// What [getPriceHistory] answers for every ad.
  List<PricePoint> priceHistory = const [];

  @override
  Future<int> countNewSince(
    DateTime since, {
    ListingFilters filters = ListingFilters.empty,
  }) async => newSince;

  @override
  Future<List<Listing>> getListings({
    ListingFilters filters = ListingFilters.empty,
    ListingSort sort = ListingSort.newest,
    int offset = 0,
    int limit = 40,
  }) async {
    if (fail) throw StateError('Offline');
    offsets.add(offset);
    lastSort = sort;
    return [
      for (var i = offset; i < (offset + limit).clamp(0, total); i++)
        interfaceListing(i),
    ];
  }

  @override
  Future<Listing?> getListingById(String id) async =>
      interfaceListing(int.parse(id.split('-').last), detail: true);

  @override
  Future<List<MotorcycleOption>> getMotorcycleOptions() async => const [
    MotorcycleOption(id: 'mt07', brand: 'Yamaha', model: 'MT-07'),
    MotorcycleOption(id: 'cb650r', brand: 'Honda', model: 'CB650R'),
  ];

  @override
  Future<List<Listing>> getAlsoListed(Listing listing) async => [];

  @override
  Future<List<Listing>> getCheaperSimilar(Listing listing) async => [];

  @override
  Future<List<PricePoint>> getPriceHistory(String listingId) async =>
      priceHistory;
}

class InterfaceSearches implements SavedSearchesRepository {
  InterfaceSearches({required bool empty})
    : values = empty
          ? []
          : [
              SavedSearch(
                id: 'search-1',
                name: 'A próxima mota para as voltas de fim de semana',
                filters: const ListingFilters(maxPrice: 7000, minYear: 2022),
                createdAt: DateTime(2026, 10, 20),
              ),
            ];

  final List<SavedSearch> values;
  bool failReads = false;
  bool failWrites = false;

  @override
  Future<List<SavedSearch>> getAll() async {
    if (failReads) throw StateError('Offline');
    return List.of(values);
  }

  @override
  Future<Map<String, int>> getMatchCounts() async => {
    for (final search in values) search.id: 3,
  };

  @override
  Future<SavedSearch> create({
    required String name,
    required ListingFilters filters,
  }) async {
    final search = SavedSearch(
      id: 'search-${values.length + 1}',
      name: name,
      filters: filters,
      createdAt: DateTime(2026, 10, 23),
    );
    values.add(search);
    return search;
  }

  @override
  Future<SavedSearch> update(SavedSearch search) async {
    if (failWrites) throw StateError('Offline');
    final index = values.indexWhere((value) => value.id == search.id);
    if (index == -1) throw StateError('Search not found');
    values[index] = search;
    return search;
  }

  @override
  Future<void> delete(String id) async {
    if (failWrites) throw StateError('Offline');
    values.removeWhere((s) => s.id == id);
  }
}

class InterfaceAlerts implements AlertsRepository {
  InterfaceAlerts(this.searches);

  final InterfaceSearches searches;
  final values = [
    for (var i = 0; i < 3; i++)
      ListingAlert(
        id: 'alert-$i',
        type: AlertType.values[i],
        listing: interfaceListing(i),
        createdAt: DateTime(2026, 10, 23, 10, i * 10),
        oldPrice: 6800,
        newPrice: 6400,
        searchId: i == 0 ? 'search-1' : null,
      ),
  ];
  final markedRead = <String>[];
  final dismissed = <String>{};
  bool allRead = false;
  bool failDismiss = false;
  Future<void>? dismissDelay;

  Iterable<ListingAlert> get _shown =>
      values.where((alert) => !dismissed.contains(alert.id));

  @override
  Future<List<ListingAlert>> getPage({
    required int limit,
    Set<AlertType> types = const {},
    int offset = 0,
  }) async => [
    for (final alert
        in _shown
            .where((alert) => types.isEmpty || types.contains(alert.type))
            .skip(offset)
            .take(limit))
      _withSearch(alert),
  ];

  @override
  Future<int> countUnread() async =>
      _shown.where((alert) => !alert.isRead).length;

  ListingAlert _withSearch(ListingAlert alert) {
    final search = searches.values
        .where((search) => search.id == alert.searchId)
        .firstOrNull;
    return ListingAlert(
      id: alert.id,
      type: alert.type,
      listing: alert.listing,
      createdAt: alert.createdAt,
      searchId: search?.id,
      searchName: search?.name,
      oldPrice: alert.oldPrice,
      newPrice: alert.newPrice,
      readAt: alert.readAt,
    );
  }

  @override
  Future<void> markRead(String id) async {
    markedRead.add(id);
    for (var i = 0; i < values.length; i++) {
      if (values[i].id == id) {
        values[i] = values[i].copyWith(readAt: DateTime.now());
      }
    }
  }

  @override
  Future<void> markAllRead() async {
    allRead = true;
    final now = DateTime.now();
    for (var i = 0; i < values.length; i++) {
      if (!values[i].isRead) values[i] = values[i].copyWith(readAt: now);
    }
  }

  @override
  Future<void> dismiss(String id) async {
    if (dismissDelay case final delay?) await delay;
    if (failDismiss) throw StateError('Offline');
    dismissed.add(id);
  }

  @override
  Future<int> dismissRead() async {
    if (failDismiss) throw StateError('Offline');
    final read = [
      for (final alert in _shown)
        if (alert.isRead) alert.id,
    ];
    dismissed.addAll(read);
    return read.length;
  }
}

class InterfaceCardPreferences implements ListingCardPreferencesRepository {
  ListingCardPreferences value = const ListingCardPreferences.defaults();
  bool failReads = false;
  bool failWrites = false;
  Future<void>? saveDelay;
  int saves = 0;

  @override
  Future<ListingCardPreferences> get(String userId) async {
    if (failReads) throw StateError('Offline');
    return value;
  }

  @override
  Future<void> save(String userId, ListingCardPreferences preferences) async {
    if (failWrites) throw StateError('Offline');
    if (saveDelay case final delay?) await delay;
    value = preferences;
    ++saves;
  }
}

class InterfaceFavourites implements FavouritesRepository {
  final values = <Favourite>[];

  @override
  Future<List<Favourite>> getAll() async => values;

  @override
  Future<List<Favourite>?> lastCopy() async => null;

  @override
  Future<Map<String, Map<String, ChecklistEntry>>> unsentChecklists() async =>
      const {};

  @override
  Future<void> keepUnsentChecklist(
    String listingId,
    Map<String, ChecklistEntry>? checklist,
  ) async {}

  @override
  Future<void> markSeen(String listingId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Nothing shared until a test says so.
class InterfaceShares implements FavouriteSharesRepository {
  final lists = <SharedList>[];
  final shared = <String, List<Favourite>>{};
  FavouriteShare current = FavouriteShare.none;

  @override
  Future<String> share() async {
    current = FavouriteShare(
      viewerEmail: current.viewerEmail,
      code: 'code',
      codeExpiresAt: DateTime(2026, 12),
    );
    return 'code';
  }

  @override
  Future<FavouriteShare> mine() async => current;

  @override
  Future<void> stop() async => current = FavouriteShare.none;

  @override
  Future<String> accept(String code) async => lists.first.ownerId;

  @override
  Future<List<SharedList>> sharedWithMe() async => List.of(lists);

  @override
  Future<void> leave(String ownerId) async =>
      lists.removeWhere((list) => list.ownerId == ownerId);

  @override
  Future<List<Favourite>> favouritesOf(String ownerId) async =>
      shared[ownerId] ?? const [];
}

class _Runs(final CollectorRun? latest) implements CollectorRunsRepository {
  @override
  Future<CollectorRun?> getLatest() async => latest;

  @override
  Future<List<CollectorRun>> getSince(DateTime since) async => [?latest];

  @override
  Future<List<CollectorRun>> getRecent(int limit) async => [?latest];
}

class _Quality implements SourceQualityRepository {
  @override
  Future<List<SourceQuality>> getAll() async => [];
}

class _Token implements GithubTokenRepository {
  @override
  Future<GithubToken> check() async =>
      const GithubToken(state: GithubTokenState.ok);
}

class _Usage implements DatabaseUsageRepository {
  @override
  Future<DatabaseUsage> get() async =>
      const DatabaseUsage(bytes: 120 * 1024 * 1024, tables: []);
}

/// Two months of the accuracy page (N.197): October ended, November filling.
class _Accuracy implements EstimateAccuracyRepository {
  @override
  Future<List<EstimateAccuracy>> months() async => [
    EstimateAccuracy(
      month: DateTime(DateTime.now().year, DateTime.now().month),
      ads: 12,
      models: 5,
      medianGapPct: 9.0,
      within10Pct: 55,
      within20Pct: 80,
      abovePct: 40,
    ),
    EstimateAccuracy(
      month: DateTime(DateTime.now().year, DateTime.now().month - 1),
      ads: 120,
      models: 18,
      medianGapPct: 8.5,
      within10Pct: 58,
      within20Pct: 84,
      abovePct: 45,
    ),
  ];
}

class _Unmatched implements UnmatchedTitlesRepository {
  @override
  Future<List<UnmatchedTitle>> get() async => const [
    // A misspelling of a catalog model: offered as its other name.
    UnmatchedTitle(brand: 'Honda', title: 'nc 75 x', ads: 7),
    // Already its name: another rule kept it out.
    UnmatchedTitle(brand: 'Honda', title: 'cb 125 r', ads: 3),
    // Nothing close.
    UnmatchedTitle(brand: 'Honda', title: 'pcx 125 abs', ads: 2),
  ];
}

/// The app's error log (N.234): one kind seen an hour ago, kept; what the
/// app reports is collected in [reports].
class InterfaceAppErrors implements AppErrorsRepository {
  final reports = <AppErrorReport>[];

  @override
  Future<void> record(AppErrorReport report) async => reports.add(report);

  @override
  Future<List<AppError>> get() async => [
    AppError(
      message: 'Null check operator used on a null value',
      stack: '#0 ListingDetailPage.build (listing_detail_page.dart:120:7)',
      route: '/deals/:id',
      build: '812',
      platform: 'web Safari',
      times: 5,
      firstSeenAt: DateTime.now().subtract(const Duration(days: 3)),
      lastSeenAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
  ];
}

class _PhotoHints implements PhotoHintReportRepository {
  @override
  Future<PhotoHintReport> get() async => PhotoHintReport(
    photos: 312,
    labels: const {'v2': 280, 'v1': 32},
    codes: const [
      PhotoHintCount(
        code: 'missing_parts',
        photos: 41,
        markedProblem: 1,
        markedFine: 6,
      ),
      PhotoHintCount(
        code: 'fallen',
        photos: 12,
        markedProblem: 4,
        markedFine: 0,
      ),
    ],
    markedProblem: 8,
    problemCaught: 6,
    markedFine: 14,
    fineFlagged: 6,
    classifier: PhotoClassifierSummary(
      samples: 22,
      problems: 8,
      accuracy: 0.77,
      trainedAt: DateTime(2026, 12, 1),
    ),
  );
}

class _ApiUsage implements ApiUsageRepository {
  @override
  Future<List<ApiUsage>> get() async => [
    ApiUsage(
      service: 'api_ninjas',
      monthRequests: 12,
      lastMonthRequests: 30,
      lastUsedOn: DateTime(2026, 11, 9),
    ),
    const ApiUsage(service: 'youtube', monthRequests: 0, lastMonthRequests: 0),
  ];
}

/// No home until one is saved.
class InterfaceHome implements HomeRepository {
  Place? place;

  @override
  Future<Place?> getHome() async => place;

  @override
  Future<void> saveHome(Place place) async => this.place = place;

  @override
  Future<List<Place>> search(String text) async => [
    if ('porto'.startsWith(text.trim().toLowerCase()))
      const Place(key: 'porto', name: 'Porto'),
  ];
}

class _Push implements PushRepository {
  @override
  Future<String?> publicKey() async => null;

  @override
  Future<QuietHours> quietHours() async => QuietHours.standard;

  @override
  Future<Set<NotificationKind>> mutedNotifications() async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Accounts implements AccountsRepository {
  _Accounts(this.admin);

  final bool admin;

  @override
  Future<bool> isAdmin() async => admin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The first minute's flag in memory (N.194).
class InterfaceFirstMinute implements FirstMinuteStore {
  InterfaceFirstMinute({required this.settled});

  bool settled;

  @override
  bool isSettled(String? userId) => settled;

  @override
  Future<void> settle(String? userId) async => settled = true;
}

/// The catalog the first minute reads (N.194): two collected models, none
/// followed, one of them a 125.
class InterfaceCatalog implements CatalogRepository {
  /// The other names each model was given (N.231).
  final aliases = <String, List<String>>{};

  // Only getModels and setDetails are asked for here.
  @override
  Future<void> setDetails(
    String motorcycleId, {
    required int? engineCcMin,
    required int? engineCcMax,
    required List<String> aliases,
  }) async => this.aliases[motorcycleId] = aliases;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());

  @override
  Future<List<CatalogModel>> getModels() async => const [
    CatalogModel(
      id: 'm-1',
      brand: 'Honda',
      model: 'NC750X',
      minYear: 2018,
      isTracked: false,
      isCollected: true,
      engineCcMin: 745,
      engineCcMax: 745,
    ),
    CatalogModel(
      id: 'm-125',
      brand: 'Honda',
      model: 'CB125R',
      minYear: 2018,
      isTracked: false,
      isCollected: true,
      engineCcMin: 125,
      engineCcMax: 125,
    ),
  ];
}
