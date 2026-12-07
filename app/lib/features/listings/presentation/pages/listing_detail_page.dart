import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/auth/session_cubit.dart';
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
import '../../../valuation/presentation/widgets/check_ad_entry.dart';
import '../widgets/photo_gallery.dart';
import '../widgets/photo_hints_card.dart';
import '../widgets/recalls_card.dart';
import '../widgets/price_history_section.dart';
import '../widgets/score_breakdown_card.dart';
import '../widgets/score_explanation_card.dart';
import '../widgets/seat_fit_card.dart';
import '../widgets/listing_report_card.dart';
import '../widgets/seller_message_card.dart';
import '../widgets/trip_card.dart';

class const ListingDetailPage({
  required final String listingId,

  /// Opened from a list of ads ([AppRoutes.fromList]): it starts on the
  /// part last read. Otherwise (a notification, an alert, a shared link)
  /// on Avaliação, about this bike.
  final bool keepSection = false,

  /// Opened by "Avaliar um anúncio" ([AppRoutes.fromCheckAd], N.195): the
  /// ad's report comes first on Avaliação, ready to send.
  final bool fromCheckAd = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage> {
  /// Whether the bike's name has scrolled out of view: the bar then
  /// names it (F.4).
  final _nameHidden = ValueNotifier(false);

  /// Whether the bar still lies over the photo (a phone only): its
  /// buttons are then light, on the photo's top shade (N.179).
  final _overPhoto = ValueNotifier(true);

  /// Below this width the photo runs edge to edge under a bar that
  /// collapses over it; the photo and the summary sit side by side from
  /// it (800 + the margins).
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
        return Scaffold(
          // On a phone the ad's own scroll view holds its bar, which
          // collapses over the photo (N.179).
          appBar: fullBleed && listing != null
              ? null
              : AppBar(
                  leading: const _BarBack(),
                  title: _BarTitle(listing: listing, nameHidden: _nameHidden),
                  actions: _barActions(listing),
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
              fromCheckAd: widget.fromCheckAd,
              fullBleed: fullBleed,
              nameHidden: _nameHidden,
              overPhoto: _overPhoto,
            ),
          },
        );
      },
    );
  }
}

class const _BarBack() extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      BackButton(onPressed: () => goBack(context, fallback: AppRoutes.deals));
}

/// Sharing and the star need the listing (the favourites page shows it).
List<Widget> _barActions(Listing? listing) => [
  if (listing != null) ...[
    ShareListingButton(listing: listing),
    FavouriteButton(listing: listing),
  ],
];

/// No title while the bike's heading is in view: it would only repeat it
/// ("O anúncio" also read as "0 anúncio", N.175). Once it has gone, the
/// bike's name and year.
class const _BarTitle({
  required final Listing? listing,
  required final ValueNotifier<bool> nameHidden,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: nameHidden,
      builder: (context, hidden, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        child: switch (listing) {
          final listing? when hidden => ListingCompactTitle(
            key: const ValueKey('compact'),
            listing: listing,
          ),
          _ => const SizedBox.shrink(),
        },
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
  required final bool fromCheckAd,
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

  /// A visitor without an account who came by a link (not a list, not
  /// "Avaliar um anúncio") is offered to check another ad (N.195).
  late final _offerAnother =
      !widget.keepSection &&
      !widget.fromCheckAd &&
      !getIt<SessionCubit>().state.signedIn;
  // Parts are built when first opened and then kept (offstage), so a
  // counter-offer being typed or a loaded chart survives switching.
  late final _opened = {_section};

  final _scroll = ScrollController();
  final _nameKey = GlobalKey();
  final _listKey = GlobalKey();

  /// On a phone: where the pinned bar ends on the screen, and the scroll
  /// offset from which it no longer lies over the photo (half way
  /// through the photo's fade). Set by each build.
  var _barBottom = 0.0;
  var _overPhotoUntil = double.infinity;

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

  /// Tells the bar whether it still lies over the photo and whether the
  /// bike's name has gone under it.
  void _checkBar() {
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox) return;
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    widget.overPhoto.value = offset < _overPhotoUntil;
    widget.nameHidden.value = _bottomOf(_nameKey, list) < _barBottom;
  }

  /// The bottom of [key]'s widget in [list]'s coordinates. The heading is
  /// in an item the list lets go once it is far above the screen (a long
  /// jump or a fast fling): then as good as minus infinity.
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
        if (widget.fromCheckAd) ListingReportCard(listing: listing),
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
        if (_offerAnother) const CheckAnotherAdCard(),
      ],
      _Section.negotiate => [
        OfferCard(listing: listing),
        PriceDropOutlookCard(listing: listing),
        FinancingCard(key: ValueKey(listing.id), listing: listing),
        SellerMessageCard(listing: listing),
        TripCard(listing: listing),
        ViewingChecklistCard(listing: listing),
        if (!widget.fromCheckAd) ListingReportCard(listing: listing),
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
    final tags = [
      sourceLabel(listing.source, language: context.language),
      if (listing.publishedAt case final published?)
        listingAgeText(published, language: context.language),
    ];
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingHeader(listing: listing, nameKey: _nameKey),
        // Labelled under the summary, not a third icon in the bar beside
        // share and the star (N.175).
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: CompareButton(listingId: listing.id, labelled: true),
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
    final rest = [
      const SizedBox(height: 20),
      DefaultTabController(
        length: _Section.values.length,
        initialIndex: _section.index,
        child: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            for (final section in _Section.values)
              Tab(text: section.label(language: context.language)),
          ],
          onTap: (index) => _select(_Section.values[index]),
        ),
      ),
      const SizedBox(height: 20),
      for (final section in _Section.values)
        if (_opened.contains(section))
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
    ];
    return Column(
      children: [
        Expanded(
          child: fullBleed
              ? _phone(context, tags, summary, rest)
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: ListView(
                      key: _listKey,
                      controller: _scroll,
                      padding: const EdgeInsets.all(20),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: PhotoGallery(
                                listingId: listing.id,
                                images: listing.images,
                                tags: tags,
                              ),
                            ),
                            const SizedBox(width: 28),
                            Expanded(flex: 4, child: summary),
                          ],
                        ),
                        ...rest,
                      ],
                    ),
                  ),
                ),
        ),
        ListingBottomBar(listing: listing),
      ],
    );
  }

  /// A phone's page: the photo edge to edge from the top of the screen,
  /// under a bar that collapses over it as the page scrolls, its buttons
  /// light on the photo's top shade, then the usual solid bar (N.179).
  Widget _phone(
    BuildContext context,
    List<String> tags,
    Widget summary,
    List<Widget> rest,
  ) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final barHeight = theme.appBarTheme.toolbarHeight ?? kToolbarHeight;
    // 4:3, as the photos, but never more than about half the screen.
    final photoHeight = math.min(size.width * 3 / 4, size.height * 0.55);
    final expanded = math.max(
      PhotoGallery.fullBleedHeight(photoHeight, listing.images.length),
      top + barHeight,
    );
    _barBottom = top + barHeight;
    _overPhotoUntil = expanded - _barBottom - barHeight / 2;
    final photo = PhotoGallery(
      listingId: listing.id,
      images: listing.images,
      tags: tags,
      fullBleed: true,
      photoHeight: photoHeight,
      topShade: _barBottom + 24,
    );
    final overlay = theme.appBarTheme.systemOverlayStyle;
    return CustomScrollView(
      key: _listKey,
      controller: _scroll,
      slivers: [
        ValueListenableBuilder(
          valueListenable: widget.overPhoto,
          builder: (context, over, _) => SliverAppBar(
            pinned: true,
            expandedHeight: expanded,
            toolbarHeight: barHeight,
            foregroundColor: over ? AppColors.onPhoto : null,
            // Over the photo the status bar is black with light icons, as
            // in the photo viewer: on the web this is theme-color, which
            // paints Safari's bars and its tint strip over the page's top
            // edge (web/index.html), so they run on into the photo's
            // shade instead of cutting a band of the page's colour.
            systemOverlayStyle: over
                ? overlay?.copyWith(
                    statusBarColor: AppColors.photoBackdrop,
                    statusBarIconBrightness: Brightness.light,
                    statusBarBrightness: Brightness.dark,
                  )
                : null,
            leading: const _BarBack(),
            title: _BarTitle(listing: listing, nameHidden: widget.nameHidden),
            actions: [..._barActions(listing), const SizedBox(width: 8)],
            flexibleSpace: FlexibleSpaceBar(background: photo),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          sliver: SliverList.list(children: [summary, ...rest]),
        ),
      ],
    );
  }
}
