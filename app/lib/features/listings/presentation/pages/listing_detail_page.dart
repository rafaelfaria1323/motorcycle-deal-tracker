import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../compare/presentation/widgets/compare_button.dart';
import '../../../favourites/domain/entities/favourite.dart';
import '../../../favourites/presentation/cubit/favourites_cubit.dart';
import '../../../favourites/presentation/favourites_text.dart';
import '../../../favourites/presentation/widgets/favourite_widgets.dart';
import '../../../favourites/presentation/widgets/viewing_checklist_card.dart';
import '../../../market/presentation/widgets/market_behaviour_section.dart';
import '../../../market/presentation/widgets/price_drop_outlook_card.dart';
import '../../../valuation/presentation/import_cost_text.dart';
import '../../../valuation/presentation/widgets/financing_card.dart';
import '../../../valuation/presentation/widgets/import_cost_card.dart';
import '../../../valuation/presentation/widgets/ownership_cost_card.dart';
import '../../domain/entities/listing.dart';
import '../bike_specs_text.dart';
import '../cubit/listing_detail_cubit.dart';
import '../cubit/listing_detail_state.dart';
import '../listing_card_text.dart';
import '../listing_detail_text.dart';
import '../listing_labels.dart';
import '../widgets/also_listed_section.dart';
import '../widgets/dealer_card.dart';
import '../widgets/description_card.dart';
import '../widgets/facts_card.dart';
import '../widgets/listing_bottom_bar.dart';
import '../widgets/listing_header.dart';
import '../widgets/listing_status_cards.dart';
import '../widgets/new_price_card.dart';
import '../widgets/offer_card.dart';
import '../../../valuation/presentation/widgets/bought_this_card.dart';
import '../widgets/photo_gallery.dart';
import '../widgets/photo_hints_card.dart';
import '../widgets/recalls_card.dart';
import '../widgets/price_history_section.dart';
import '../widgets/score_breakdown_card.dart';
import '../widgets/score_explanation_card.dart';
import '../widgets/seat_fit_card.dart';
import '../widgets/listing_report_card.dart';
import '../widgets/seller_message_card.dart';

class const ListingDetailPage({
  required final String listingId,

  /// Opened from a list of ads ([AppRoutes.fromList]): it starts on the
  /// part last read. Otherwise (a notification, an alert, a shared link)
  /// on Avaliação, about this bike.
  final bool keepSection = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage> {
  /// Whether the bike's name has scrolled out of view: the bar then
  /// names it (F.4).
  final _nameHidden = ValueNotifier(false);

  /// Whether the photo still reaches under the bar (a phone only): the
  /// bar is then clear, with round dark buttons on the photo (N.179).
  final _overPhoto = ValueNotifier(true);

  /// Below this width the photo runs edge to edge and under the bar; the
  /// photo and the summary sit side by side from it (800 + the margins).
  static const _sideBySideWidth = 840.0;

  @override
  void dispose() {
    _nameHidden.dispose();
    _overPhoto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listingId = widget.listingId;
    final fullBleed = MediaQuery.sizeOf(context).width < _sideBySideWidth;
    return BlocBuilder<ListingDetailCubit, ListingDetailState>(
      builder: (context, state) {
        final listing = state.status == .success ? state.listing : null;
        final photoFirst = fullBleed && listing != null;
        return Scaffold(
          extendBodyBehindAppBar: photoFirst,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(kToolbarHeight),
            child: ValueListenableBuilder(
              valueListenable: _overPhoto,
              builder: (context, over, _) =>
                  _bar(context, listing, overPhoto: photoFirst && over),
            ),
          ),
          body: switch (state.status) {
            .loading => const Center(child: CircularProgressIndicator()),
            .notFound => StateMessage(
              icon: Icons.search_off,
              title: context.strings.listingNotFound,
              message: context.strings.itMayHaveBeenRemovedOrLinkIs,
              actionLabel: context.strings.viewDeals,
              onAction: () => context.go(AppRoutes.deals),
            ),
            .failure => StateMessage(
              icon: Icons.cloud_off,
              title: context.strings.couldNotLoadListing,
              message: context.strings.checkYourConnectionAndTryAgain,
              actionLabel: context.strings.retry,
              onAction: () =>
                  context.read<ListingDetailCubit>().load(listingId),
            ),
            .success => _Content(
              listing: state.listing!,
              keepSection: widget.keepSection,
              fullBleed: fullBleed,
              nameHidden: _nameHidden,
              overPhoto: _overPhoto,
            ),
          },
        );
      },
    );
  }

  /// Over the photo: clear, light icons in round dark buttons and no
  /// title. Past it: the usual bar, naming the bike once its heading has
  /// gone too.
  AppBar _bar(
    BuildContext context,
    Listing? listing, {
    required bool overPhoto,
  }) {
    Widget button(Widget child) =>
        overPhoto ? _OnPhotoButton(child: child) : child;
    return AppBar(
      backgroundColor: overPhoto ? AppColors.overPhotoBar : null,
      surfaceTintColor: overPhoto ? AppColors.overPhotoBar : null,
      shadowColor: overPhoto ? AppColors.overPhotoBar : null,
      scrolledUnderElevation: overPhoto ? 0 : null,
      systemOverlayStyle: overPhoto ? SystemUiOverlayStyle.light : null,
      leading: button(
        BackButton(onPressed: () => goBack(context, fallback: AppRoutes.deals)),
      ),
      title: ValueListenableBuilder(
        valueListenable: _nameHidden,
        builder: (context, hidden, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          layoutBuilder: (current, previous) => Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [...previous, ?current],
          ),
          child: switch (listing) {
            final listing? when hidden && !overPhoto => ListingCompactTitle(
              key: const ValueKey('compact'),
              listing: listing,
            ),
            // No title while the heading is in view: it would only
            // repeat it ("O anúncio" also read as "0 anúncio", N.175).
            _ => const SizedBox.shrink(),
          },
        ),
      ),
      // Sharing and the star need the listing (the favourites page
      // shows it).
      actions: [
        if (listing != null) ...[
          button(ShareListingButton(listing: listing)),
          button(FavouriteButton(listing: listing)),
          if (overPhoto) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

/// A bar button drawn on the photo: light on a round dark scrim, as the
/// gallery's own controls.
class const _OnPhotoButton({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            backgroundColor: AppColors.photoControlScrim,
            foregroundColor: AppColors.onPhoto,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The four parts of the page, picked at the top so the page stays short:
/// the verdict, the ad's own details, the market and negotiating.
enum _Section {
  verdict,
  details,
  market,
  negotiate;

  String label({AppLanguage language = .portuguese}) => switch (this) {
    verdict => language.messages.assessment,
    details => language.messages.details,
    market => language.messages.market,
    negotiate => language.messages.negotiate,
  };
}

class const _Content({
  required final Listing listing,
  required final bool keepSection,
  required final bool fullBleed,
  required final ValueNotifier<bool> nameHidden,
  required final ValueNotifier<bool> overPhoto,
}) extends StatefulWidget {
  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  // Kept while the app runs, so going from one listing of a list to the
  // next opens the part that was being compared.
  static var _lastSection = _Section.verdict;

  late var _section = widget.keepSection ? _lastSection : _Section.verdict;
  // Parts are built when first opened and then kept (offstage), so a
  // counter-offer being typed or a loaded chart survives switching.
  late final _opened = {_section};

  final _scroll = ScrollController();
  final _nameKey = GlobalKey();
  final _photoKey = GlobalKey();
  final _listKey = GlobalKey();

  Listing get listing => widget.listing;

  /// How the ad was when last opened as a favourite, kept before this
  /// opening is recorded, so the page says what changed since (N.97).
  late final FavouriteSeen? _seenBefore;

  @override
  void initState() {
    super.initState();
    final favourites = getIt<FavouritesCubit>();
    _seenBefore = favourites.state.favouriteOf(listing.id)?.seen;
    // After the frame: the favourites' widgets rebuild on it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => favourites.markSeen(listing),
    );
    _lastSection = _section;
    _scroll.addListener(_scheduleCheck);
    // Another ad opened in place starts with its photo under the bar.
    _scheduleCheck();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  var _checkPending = false;

  /// Measured once the frame is laid out: during a scroll the positions
  /// are still the last frame's.
  void _scheduleCheck() {
    if (_checkPending) return;
    _checkPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPending = false;
      if (mounted) _checkBar();
    });
  }

  /// Tells the bar whether the photo still reaches under it and whether
  /// the bike's name has gone above it. With the photo edge to edge the
  /// list runs under the bar, so "above" is the bar's bottom, not the
  /// list's top.
  void _checkBar() {
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox) return;
    final top = widget.fullBleed ? MediaQuery.paddingOf(context).top : 0.0;
    widget.overPhoto.value = _bottomOf(_photoKey, list) > top;
    widget.nameHidden.value = _bottomOf(_nameKey, list) < top;
  }

  /// The bottom of [key]'s widget in [list]'s coordinates. The heading
  /// and the photo are in the list's first item, which the list lets go
  /// once it is far above the screen (a long jump or a fast fling): then
  /// as good as minus infinity.
  double _bottomOf(GlobalKey key, RenderBox list) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox) return double.negativeInfinity;
    return box.localToGlobal(Offset(0, box.size.height), ancestor: list).dy;
  }

  void _select(_Section section) => setState(() {
    _section = section;
    _lastSection = section;
    _opened.add(section);
  });

  List<Widget> _cards(_Section section) {
    final description = listing.description;
    return switch (section) {
      _Section.verdict => [
        if (listing.dealScore == null)
          SectionCard(
            title: context.strings.whyThisScore,
            children: [Text(context.strings.thisListingDoesNotHaveScoreYet)],
          )
        else
          ScoreExplanationCard(listing: listing),
        ScoreBreakdownCard(listing: listing),
        RecallsCard(recalls: listing.recalls, applying: true),
        PhotoHintsCard(listing: listing),
        AlsoListedSection(listing: listing),
        DealerCard(listing: listing),
      ],
      _Section.negotiate => [
        OfferCard(listing: listing),
        PriceDropOutlookCard(listing: listing),
        FinancingCard(key: ValueKey(listing.id), listing: listing),
        SellerMessageCard(listing: listing),
        ViewingChecklistCard(listing: listing),
        ListingReportCard(listing: listing),
        BoughtThisCard(listing: listing),
      ],
      _Section.market => [
        MarketBehaviourSection(listing: listing),
        RecallsCard(recalls: listing.recalls, applying: false),
        PriceHistorySection(listing: listing),
        NewPriceCard(listing: listing),
        if (listing.askingPrice case final asking?)
          ImportCostCard(
            key: ValueKey(listing.id),
            estimate: asking,
            against: ImportComparison.listing,
            year: listing.year,
            mileage: listing.mileage,
            engineCc: listing.engineCc,
            folded: true,
          ),
        OwnershipCostCard(listing: listing),
      ],
      _Section.details => [
        if (bikeFacts(listing, language: context.language) case final facts
            when facts.isNotEmpty)
          FactsCard(title: context.strings.bike, facts: facts),
        if (specFacts(
              listing.specs,
              listing.maintenance,
              language: context.language,
            )
            case final specs when specs.isNotEmpty)
          FactsCard(
            title: context.strings.specsTitle,
            facts: specs,
            footnote: context.strings.specsFootnote,
          ),
        SeatFitCard(
          key: ValueKey(listing.id),
          seatHeightMm: listing.specs?.seatHeightMm,
        ),
        if ((description?.isNotEmpty ?? false) ||
            (listing.variant?.isNotEmpty ?? false))
          DescriptionCard(
            description: description,
            title: listing.variant,
            titleLabel: listing.source == 'standvirtual'
                ? context.strings.adVersionOnSite
                : context.strings.adTitleOnSite,
          ),
        FactsCard(
          title: context.strings.theListing,
          facts: adFacts(listing, language: context.language),
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final fullBleed = widget.fullBleed;
    // Edge to edge, only the photo touches the sides.
    Widget inset(Widget child) => fullBleed
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: child,
          )
        : child;
    return Column(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: ListView(
                key: _listKey,
                controller: _scroll,
                padding: fullBleed
                    ? const EdgeInsets.only(bottom: 20)
                    : const EdgeInsets.all(20),
                children: [
                  Builder(
                    builder: (context) {
                      final photo = PhotoGallery(
                        key: _photoKey,
                        listingId: listing.id,
                        fullBleed: fullBleed,
                        topInset: fullBleed
                            ? MediaQuery.paddingOf(context).top
                            : 0,
                        images: listing.images,
                        tags: [
                          sourceLabel(
                            listing.source,
                            language: context.language,
                          ),
                          if (listing.publishedAt case final published?)
                            listingAgeText(
                              published,
                              language: context.language,
                            ),
                        ],
                      );
                      final summary = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListingHeader(listing: listing, nameKey: _nameKey),
                          // Labelled under the summary, not a third icon
                          // in the bar beside share and the star (N.175).
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: CompareButton(
                                listingId: listing.id,
                                labelled: true,
                              ),
                            ),
                          ),
                          ListingStatusCards(listing: listing),
                          if (favouriteChangesText(
                                _seenBefore,
                                listing,
                                language: context.language,
                              )
                              case final changes?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: FavouriteChangesLine(text: changes),
                            ),
                          FavouriteNoteCard(listingId: listing.id),
                        ],
                      );
                      if (!fullBleed) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: photo),
                            const SizedBox(width: 28),
                            Expanded(flex: 4, child: summary),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          photo,
                          const SizedBox(height: 24),
                          inset(summary),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  inset(
                    DefaultTabController(
                      length: _Section.values.length,
                      initialIndex: _section.index,
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          for (final section in _Section.values)
                            Tab(
                              text: section.label(language: context.language),
                            ),
                        ],
                        onTap: (index) => _select(_Section.values[index]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final section in _Section.values)
                    if (_opened.contains(section))
                      inset(
                        Offstage(
                          offstage: section != _section,
                          child: TickerMode(
                            enabled: section == _section,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _cards(section),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        ListingBottomBar(listing: listing),
      ],
    );
  }
}
