import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_brand.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../collector_status/presentation/collection_text.dart';
import '../../../compare/presentation/widgets/compare_fab.dart';
import '../../../valuation/presentation/widgets/check_ad_entry.dart';
import '../../domain/entities/listing_card_preferences.dart';
import '../../domain/entities/listing_filters.dart';
import '../cubit/first_minute_cubit.dart';
import '../cubit/listing_card_preferences_cubit.dart';
import '../cubit/listings_cubit.dart';
import '../cubit/listings_state.dart';
import '../widgets/deals_header.dart';
import '../widgets/deals_list_item.dart';
import '../widgets/first_minute_card.dart';
import '../widgets/listing_card.dart';
import '../widgets/listing_card_skeleton.dart';

class const DashboardPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: const CompareFab(),
      appBar: AppBar(
        title: MediaQuery.sizeOf(context).width < 840
            ? LayoutBuilder(
                builder: (context, constraints) => AppBrand(
                  compact:
                      constraints.maxWidth < 200 ||
                      MediaQuery.textScalerOf(context).scale(16) > 20,
                ),
              )
            : Text(context.strings.deals),
        // "Avaliar um anúncio", Ofertas' first action (N.195): in the bar,
        // so the first ad keeps its place near the top.
        actions: const [CheckAdEntry(), SizedBox(width: 8)],
      ),
      body: _OffersScroll(
        builder: (context, scroll) => BlocBuilder<ListingsCubit, ListingsState>(
          builder: (context, state) {
            final cubit = context.read<ListingsCubit>();
            final loading =
                state.status == .initial || state.status == .loading;

            final list = RefreshIndicator(
              onRefresh: cubit.load,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0 &&
                      notification.metrics.axis == Axis.vertical &&
                      notification.metrics.extentAfter < 800) {
                    Future.microtask(cubit.loadMore);
                  }
                  return false;
                },
                child: CustomScrollView(
                  key: ValueKey((state.filters, state.sort)),
                  controller: scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // The first minute's questions, for a newcomer (N.194).
                    const SliverToBoxAdapter(child: _FirstMinute()),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: DealsHeader(state: state),
                      ),
                    ),
                    if (!loading && state.savedAt != null)
                      SliverToBoxAdapter(
                        child: _SavedListNote(
                          savedAt: state.savedAt!,
                          onRefresh: cubit.load,
                        ),
                      ),
                    if (loading)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: _OffersGrid(
                          itemCount: 6,
                          itemBuilder: (_, _) => const ListingCardSkeleton(),
                        ),
                      )
                    else if (state.status == .failure)
                      SliverFillRemaining(
                        child: StateMessage(
                          icon: Icons.cloud_off,
                          title: context.strings.couldNotLoadDeals,
                          message:
                              context.strings.checkYourConnectionAndTryAgain,
                          actionLabel: context.strings.retry,
                          onAction: cubit.load,
                        ),
                      )
                    else if (state.listings.isEmpty)
                      SliverFillRemaining(
                        child: StateMessage(
                          icon: Icons.search_off,
                          title: state.filters.appliedCount > 0
                              ? context.strings.noListingsMatchTheseFilters
                              : context.strings.noListingsYet,
                          message: state.filters.appliedCount > 0
                              ? context.strings.tryWideningYourSearchCriteria
                              : context.strings.followAModelAndItsAdsAppearHere,
                          actionLabel: state.filters.appliedCount > 0
                              ? context.strings.clearFilters
                              : context.strings.chooseModels,
                          onAction: state.filters.appliedCount > 0
                              ? () => cubit.applyFilters(ListingFilters.empty)
                              : () {
                                  unawaited(
                                    context
                                        .push<void>(AppRoutes.models)
                                        .then((_) => cubit.load()),
                                  );
                                },
                          // When to look again (N.176).
                          footnote: state.filters.appliedCount > 0
                              ? null
                              : nextCollectionText(
                                  DateTime.now(),
                                  language: context.language,
                                ),
                        ),
                      )
                    else
                      BlocBuilder<
                        ListingCardPreferencesCubit,
                        ListingCardPreferencesState
                      >(
                        bloc: getIt<ListingCardPreferencesCubit>(),
                        builder: (context, cards) => SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: _OffersGrid(
                            preferences: cards.preferences,
                            itemCount: state.listings.length,
                            itemBuilder: (context, index) => DealsListItem(
                              listing: state.listings[index],
                              preferences: cards.preferences,
                            ),
                          ),
                        ),
                      ),
                    if (state.loadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                ),
              ),
            );
            if (state.newCount == 0 || state.status != .success) return list;
            return Stack(
              children: [
                list,
                Positioned(
                  top: 8,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: _NewListingsPill(
                      count: state.newCount,
                      onTap: () {
                        if (scroll.hasClients) scroll.jumpTo(0);
                        unawaited(cubit.load());
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The first minute's card (N.194) while the newcomer hasn't answered it.
class const _FirstMinute() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cubit = getIt<FirstMinuteCubit>();
    return BlocBuilder<FirstMinuteCubit, FirstMinuteState>(
      bloc: cubit,
      builder: (context, state) => state.asking
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: FirstMinuteCard(
                cubit: cubit,
                hasA1Models: state.hasA1Models,
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Says the list on screen is the one saved on the device, from when,
/// while the database doesn't answer (N.201); a tap asks again.
class const _SavedListNote({
  required final DateTime savedAt,
  required final VoidCallback onRefresh,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.cloud_off, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.strings.showingSavedList(
                      date: Formatters.date(savedAt),
                      time: Formatters.time(savedAt),
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onRefresh,
                child: Text(context.strings.refresh),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Keeps Ofertas' scroll position in one controller across the list's
/// rebuilds, so the new-ads pill can bring it back to the top.
class const _OffersScroll({
  required final Widget Function(BuildContext, ScrollController) builder,
}) extends StatefulWidget {
  @override
  State<_OffersScroll> createState() => _OffersScrollState();
}

class _OffersScrollState extends State<_OffersScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// "3 anúncios novos" over the top of Ofertas, on return to the app once
/// the list is a while old (F.7): a tap shows them.
class const _NewListingsPill({
  required final int count,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.strings.showNewListings,
    child: FilledButton.icon(
      icon: const Icon(Icons.arrow_upward, size: 18),
      label: Text(
        context.strings.newListingsSinceLoad(count: count),
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: onTap,
    ),
  );
}

class const _OffersGrid({
  required final int itemCount,
  required final IndexedWidgetBuilder itemBuilder,
  final ListingCardPreferences preferences =
      const ListingCardPreferences.defaults(),
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final columns = ((constraints.crossAxisExtent + 16) / 316).floor().clamp(
        1,
        3,
      );
      // Natural-height cards keep enlarged text readable instead of clipping
      // it into a fixed grid cell.
      if (columns == 1 || MediaQuery.textScalerOf(context).scale(16) > 20) {
        return SliverList.separated(
          itemCount: itemCount,
          itemBuilder: itemBuilder,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
        );
      }
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: ListingCard.gridHeight(
            context,
            preferences: preferences,
          ),
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    },
  );
}
