import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/collector_status/presentation/collection_status_page.dart';
import '../../features/alerts/presentation/cubit/alerts_cubit.dart';
import '../../features/favourites/presentation/cubit/favourites_cubit.dart';
import '../../features/listings/presentation/cubit/listing_detail_cubit.dart';
import '../../features/listings/presentation/cubit/first_minute_cubit.dart';
import '../../features/listings/presentation/cubit/listings_cubit.dart';
import '../../features/saved_searches/presentation/cubit/saved_searches_cubit.dart';
import '../../features/compare/presentation/compare_text.dart';
import '../../features/alerts/presentation/pages/alerts_page.dart';
import '../../features/valuation/presentation/pages/ad_shortcut_page.dart';
import '../../features/valuation/presentation/pages/bike_value_page.dart';
import '../../features/valuation/presentation/maintenance_guide_text.dart';
import '../../features/valuation/presentation/pages/maintenance_guides_page.dart';
import '../../features/valuation/presentation/pages/my_bikes_page.dart';
import '../../features/valuation/presentation/pages/bike_services_page.dart';
import '../../features/valuation/presentation/pages/sell_bike_page.dart';
import '../../features/valuation/presentation/widgets/owned_bike_guide.dart';
import '../../features/compare/presentation/pages/compare_page.dart';
import '../../features/listings/presentation/pages/dashboard_page.dart';
import '../../features/listings/presentation/pages/dealer_page.dart';
import '../../features/favourites/presentation/pages/accept_share_page.dart';
import '../../features/favourites/presentation/pages/favourites_page.dart';
import '../../features/favourites/presentation/pages/shared_favourites_page.dart';
import '../../features/listings/presentation/pages/listing_detail_page.dart';
import '../../features/market/presentation/pages/model_market_page.dart';
import '../../features/saved_searches/presentation/pages/saved_searches_page.dart';
import '../../features/listings/presentation/pages/tracked_models_page.dart';
import '../../features/alerts/presentation/pages/weekly_summary_page.dart';
import '../../features/listings/presentation/photo_viewer_args.dart';
import '../../features/listings/presentation/widgets/photo_gallery.dart';
import '../../features/settings/presentation/accounts_page.dart';
import '../../features/usage/presentation/usage_page.dart';
import '../../features/accuracy/presentation/accuracy_page.dart';
import '../../features/settings/presentation/join_page.dart';
import '../../features/settings/presentation/more_page.dart';
import '../../core/platform/notification_link.dart';
import '../di/injection.dart';
import '../shell/app_shell.dart';
import 'app_routes.dart';

/// The navigator above the tabs: a listing and its photos open on it, so
/// they cover the tab bar and back returns to whichever tab opened them.
final _rootNavigator = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigator,
  initialLocation: AppRoutes.deals,
  redirect: (context, state) {
    final url = state.uri.toString();
    if (url.contains('error_code=') ||
        url.contains('access_token=') ||
        url.contains('error=')) {
      return AppRoutes.deals;
    }
    // A shared link opened in the Android app: `/#/deals/<id>`.
    return appLinkLocation(state.uri);
  },
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.deals,
              builder: (context, state) {
                final cubit = getIt<ListingsCubit>();
                if (cubit.state.status == .initial) cubit.load();
                // The first minute's questions, asked once (N.194).
                final firstMinute = getIt<FirstMinuteCubit>();
                if (!firstMinute.loaded) firstMinute.load();
                // .value: the cubit is shared, so this route must not close it.
                return BlocProvider.value(
                  value: cubit,
                  child: const DashboardPage(),
                );
              },
              routes: [
                // Opened with `push` from any tab; from a notification
                // (`go`) the Ofertas list is beneath it.
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootNavigator,
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return BlocProvider(
                      create: (_) => getIt<ListingDetailCubit>()..load(id),
                      child: ListingDetailPage(
                        listingId: id,
                        keepSection: state.extra == AppRoutes.fromList,
                        fromCheckAd: state.extra == AppRoutes.fromCheckAd,
                      ),
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'photos',
                      parentNavigatorKey: _rootNavigator,
                      // A reloaded or typed address has no photos with it.
                      redirect: (context, state) =>
                          PhotoViewerArgs.fromExtra(state.extra) == null
                          ? AppRoutes.listingDetail(state.pathParameters['id']!)
                          : null,
                      pageBuilder: (context, state) => MaterialPage<void>(
                        key: state.pageKey,
                        fullscreenDialog: true,
                        child: FullScreenGallery(
                          listingId: state.pathParameters['id']!,
                          args: PhotoViewerArgs.fromExtra(state.extra)!,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.favourites,
              builder: (context, state) {
                // Opened directly (a reload), the shell may not have
                // loaded them yet.
                final cubit = getIt<FavouritesCubit>();
                if (cubit.state.status == .initial) cubit.load();
                return const FavouritesPage();
              },
            ),
          ],
        ),
        // Pesquisas has its own tab again (F.12): as a part of Alertas
        // (F.9) people could not find it.
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.searches,
              builder: (context, state) => BlocProvider.value(
                value: getIt<SavedSearchesCubit>()..load(),
                child: const SavedSearchesPage(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.alerts,
              builder: (context, state) => BlocProvider.value(
                value: getIt<AlertsCubit>()..load(),
                child: const AlertsPage(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.more,
              builder: (context, state) => const MorePage(),
            ),
          ],
        ),
      ],
    ),
    // Outside the shell: a full page with a back button, opened from Mais.
    GoRoute(
      path: AppRoutes.models,
      builder: (context, state) => const TrackedModelsPage(),
    ),
    GoRoute(
      path: AppRoutes.modelMarket,
      builder: (context, state) => const ModelMarketPage(),
    ),
    GoRoute(
      path: AppRoutes.bikeValue,
      builder: (context, state) =>
          BikeValuePage(requestId: state.uri.queryParameters['request']),
    ),
    GoRoute(
      path: AppRoutes.importBike,
      builder: (context, state) =>
          const BikeValuePage(mode: ValuationMode.importing),
    ),
    GoRoute(
      path: AppRoutes.checkAd,
      builder: (context, state) => BikeValuePage(
        mode: ValuationMode.checkingAd,
        initialLink: state.uri.queryParameters['link'],
      ),
    ),
    // The iPhone shortcut's key and setup (N.110).
    GoRoute(
      path: AppRoutes.adShortcut,
      builder: (context, state) => const AdShortcutPage(),
    ),
    GoRoute(
      path: AppRoutes.accounts,
      builder: (context, state) => const AccountsPage(),
    ),
    GoRoute(
      path: AppRoutes.collectionStatus,
      builder: (context, state) => const CollectionStatusPage(),
    ),
    GoRoute(
      path: AppRoutes.usage,
      builder: (context, state) => const UsagePage(),
    ),
    GoRoute(
      path: AppRoutes.accuracy,
      builder: (context, state) => const AccuracyPage(),
    ),
    // Also opened by a tap on the Monday notification (`/#/summary`).
    GoRoute(
      path: AppRoutes.summary,
      builder: (context, state) => const WeeklySummaryPage(),
    ),
    GoRoute(
      path: AppRoutes.myBike,
      builder: (context, state) => const MyBikesPage(),
    ),
    GoRoute(
      path: AppRoutes.bikeServicesPath,
      builder: (context, state) =>
          BikeServicesPage(owned: state.uri.queryParameters['owned'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.sellBikePath,
      builder: (context, state) =>
          SellBikePage(owned: state.uri.queryParameters['owned'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.maintenanceGuidesPath,
      builder: (context, state) => MaintenanceGuidesPage(
        bike: state.uri.queryParameters['bike'],
        owned: state.uri.queryParameters['owned'],
      ),
    ),
    // An unknown guide (an old link) shows the list.
    GoRoute(
      path: AppRoutes.maintenanceGuidePath,
      builder: (context, state) {
        final bike = state.uri.queryParameters['bike'];
        final owned = state.uri.queryParameters['owned'];
        return switch (guideNamed(state.uri.queryParameters['guide'])) {
          final guide? when owned != null => OwnedBikeGuide(
            guide: guide,
            bike: bike,
            owned: owned,
          ),
          final guide? => MaintenanceGuidePage(guide: guide, bike: bike),
          null => MaintenanceGuidesPage(bike: bike, owned: owned),
        };
      },
    ),
    GoRoute(
      path: AppRoutes.dealerPath,
      builder: (context, state) =>
          DealerPage(name: state.uri.queryParameters['name'] ?? ''),
    ),
    // An invite link (`/#/join?code=…`), opened from a message.
    GoRoute(
      path: AppRoutes.join,
      builder: (context, state) =>
          JoinPage(code: state.uri.queryParameters['code'] ?? ''),
    ),
    // A shared list's link (`/#/share?code=…`, 16.11), from a message.
    GoRoute(
      path: AppRoutes.share,
      builder: (context, state) =>
          AcceptSharePage(code: state.uri.queryParameters['code'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.sharedFavouritesPath,
      builder: (context, state) => SharedFavouritesPage(
        ownerId: state.uri.queryParameters['owner'] ?? '',
      ),
    ),
    GoRoute(
      path: AppRoutes.comparePath,
      builder: (context, state) =>
          ComparePage(ids: parseCompareIds(state.uri.queryParameters['ids'])),
    ),
  ],
);
