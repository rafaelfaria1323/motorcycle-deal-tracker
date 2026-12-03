import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/domain/repositories/listings_repository.dart';
import '../compare_text.dart';
import '../cubit/compare_cubit.dart';
import '../widgets/compare_row_view.dart';
import '../../../listings/presentation/photo_url.dart';
import '../../../listings/presentation/widgets/listing_photo.dart';
import '../../../../core/localization/localizations.dart';

/// Up to three listings side by side, one column each, the best value of
/// each row highlighted. The ids live in the address, so the page survives
/// a reload and can be shared.
class const ComparePage({required final List<String> ids, super.key})
    extends StatefulWidget {
  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  late Future<List<Listing>> _future = _load();

  Future<List<Listing>> _load() async {
    final repository = getIt<ListingsRepository>();
    final found = await Future.wait(widget.ids.map(repository.getListingById));
    return [for (final l in found) ?l];
  }

  @override
  void didUpdateWidget(ComparePage old) {
    super.didUpdateWidget(old);
    if (old.ids.join(',') != widget.ids.join(',')) _future = _load();
  }

  void _remove(String id) {
    final cubit = getIt<CompareCubit>();
    if (cubit.contains(id)) cubit.toggle(id);
    final rest = [
      for (final other in widget.ids)
        if (other != id) other,
    ];
    if (rest.isEmpty) {
      _close();
    } else {
      // In place of this entry, so back doesn't bring the removed one back.
      Router.neglect(context, () => context.replace(AppRoutes.compare(rest)));
    }
  }

  void _close() => goBack(context, fallback: AppRoutes.deals);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _close),
        title: Text(context.strings.compare),
      ),
      body: FutureBuilder<List<Listing>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StateMessage(
              icon: Icons.cloud_off,
              title: context.strings.couldNotLoadListings,
              message: context.strings.checkYourConnectionAndTryAgain,
              actionLabel: context.strings.retry,
              onAction: () => setState(() => _future = _load()),
            );
          }
          final listings = snapshot.data;
          if (listings == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (listings.length < 2) {
            return StateMessage(
              icon: Icons.compare_arrows,
              title: context.strings.chooseAtLeastTwoListings,
              message: context.strings.inDealsPressAndHoldListingOrUse(
                maxCompared: (maxCompared).toString(),
              ),
              actionLabel: context.strings.viewDeals,
              onAction: () => context.go(AppRoutes.deals),
            );
          }
          return _Table(listings: listings, onRemove: _remove);
        },
      ),
    );
  }
}

class const _Table({
  required final List<Listing> listings,
  required final ValueChanged<String> onRemove,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (:known, :unknown) = splitUnknownRows(
      compareRows(listings, language: context.language),
    );
    final theme = Theme.of(context);

    // The photos scroll away; the names stay pinned under the bar, so a
    // row far down still shows which column is which bike (N.180).
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(
            child: _Columns(
              children: [
                for (final l in listings)
                  _Photo(listing: l, onRemove: () => onRemove(l.id)),
              ],
            ),
          ),
        ),
        PinnedHeaderSliver(child: _Names(listings: listings)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverList.list(
            children: [
              for (final (i, row) in known.indexed) ...[
                if (i > 0) const Divider(height: 16),
                CompareRowView(row),
              ],
              // What nobody's ad says, named once instead of rows of dashes
              // (N.189).
              if (unknownRowsText(unknown) case final rows?) ...[
                const Divider(height: 16),
                Text(
                  context.strings.compareNoData(rows: rows),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One cell per listing, side by side, as the rows lay out their values.
class const _Columns({required final List<Widget> children})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: child),
      ],
    ],
  );
}

/// The listings' names, pinned over the rows.
class const _Names({required final List<Listing> listings})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Columns(
              children: [
                for (final listing in listings)
                  Text(
                    [
                      listing.brand,
                      listing.model,
                      if (listing.year != null) '${listing.year}',
                    ].join(' '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
              ],
            ),
            const Divider(height: 16),
          ],
        ),
      ),
    );
  }
}

class const _Photo({
  required final Listing listing,
  required final VoidCallback onRemove,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        InkWell(
          onTap: () => context.push(
            AppRoutes.listingDetail(listing.id),
            extra: AppRoutes.fromList,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ListingPhoto(
                url: listing.images.isEmpty ? null : listing.images.first,
                // Narrower than a card: the card's size is enough.
                box: cardPhotoBox(
                  MediaQuery.sizeOf(context).width,
                  MediaQuery.devicePixelRatioOf(context),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            tooltip: context.strings.removeFromComparison,
            icon: const Icon(Icons.close),
            onPressed: onRemove,
          ),
        ),
      ],
    );
  }
}
