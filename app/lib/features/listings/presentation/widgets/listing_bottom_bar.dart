import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/app_build.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/widgets/share_or_copy.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../usage/domain/usage_feature.dart';
import '../../../usage/presentation/count_use.dart';
import '../../domain/entities/listing.dart';
import '../listing_card_text.dart';
import '../listing_detail_text.dart';
import '../listing_labels.dart';

/// The bar fixed below the ad, always in reach: the next step after
/// reading is the seller's ad, beside the price and where it sits
/// against the market.
class const ListingBottomBar({required final Listing listing, super.key})
    extends StatelessWidget {
  Future<void> _openOriginal(BuildContext context) async {
    final messageStrings = context.strings;

    countUse(UsageFeature.adOriginal);
    final uri = adAddress(listing);
    final opened = uri != null && await openAd(uri);

    if (!opened && context.mounted) {
      showMessage(
        ScaffoldMessenger.of(context),
        messageStrings.couldNotOpenListing,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The tab bar's colour, which Safari's bottom toolbar is tinted with.
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: LayoutBuilder(
                  // As Stitch's ad page: the price and the score on the
                  // left, the seller's ad on the right; the button takes
                  // at most about two thirds, its label shortened beyond.
                  builder: (context, constraints) => Row(
                    children: [
                      Expanded(child: _PriceSummary(listing: listing)),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.65,
                        ),
                        child: FilledButton.icon(
                          onPressed: () => _openOriginal(context),
                          icon: const Icon(Icons.open_in_new),
                          label: Text(
                            originalLinkLabel(
                              listing.source,
                              language: context.language,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bar's left side: the price, and under it where the price sits
/// against the market, coloured as the summary's box ("8,2 % abaixo da
/// mediana"), so it still says whether to look once the summary has
/// scrolled away. Not the bike's name (the top bar has it) nor the Deal
/// Score (the summary's tile has it), N.175.
class const _PriceSummary({required final Listing listing})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = context.language;
    final position = cardMarketPositionText(listing, language: language);
    final pct = listing.marketPosition ?? 0;
    final colors = AppColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          listing.priceLabel(language: language),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
        if (position != null)
          Text(
            position,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: pct >= 0.05
                  ? colors.positive
                  : pct <= -0.05
                  ? colors.negative
                  : theme.colorScheme.onSurfaceVariant,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
      ],
    );
  }
}

/// Sends the ad to someone: the app's page of it, with the bike, its price
/// and the seller's ad (F.4). Where there is no share sheet, it is copied.
/// In the page's bar, as on Stitch's ad page.
class const ShareListingButton({required final Listing listing, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.strings.shareListing,
    onPressed: () => shareOrCopy(
      ScaffoldMessenger.of(context),
      title: listing.nameAndYear,
      text: listingShareText(listing, language: context.language),
      url: listingLink(webOrigin, listing.id),
      language: context.language,
    ),
    icon: const Icon(Icons.ios_share),
  );
}
