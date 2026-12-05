import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/platform/open_ad.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/page_intro.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../listings/domain/entities/bike_care_sheet.dart';
import '../../../listings/presentation/widgets/facts_card.dart';
import '../../domain/entities/guide_video.dart';
import '../care_sheet_text.dart';
import '../guide_shops_text.dart';
import '../maintenance_guide_text.dart';
import '../widgets/care_sheet_section.dart';
import '../widgets/guide_video_card.dart';

/// The maintenance guides (N.162), from "A minha mota": for one of the
/// account's bikes ([bike], its brand and model, searched with the
/// videos; [owned], its id, for its manual's figures, N.163) or for any.
/// Needs no account: the text is the app's own.
class const MaintenanceGuidesPage({
  final String? bike,
  final String? owned,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final bike = this.bike;
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(strings.maintenanceGuides),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // The bar names the page; the bike they are for stays (N.182).
          if (bike != null) ...[
            Text(
              strings.maintenanceGuidesFor(bike: bike),
              style: AppTheme.sectionLabel(context),
            ),
            const SizedBox(height: 6),
          ],
          PageIntro(description: strings.maintenanceGuidesIntro),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final guide in MaintenanceGuide.values)
                  ListTile(
                    leading: Icon(guideIcon(guide)),
                    title: Text(guideText(guide, language: language).title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => unawaited(
                      context.push(
                        AppRoutes.maintenanceGuide(
                          guide.name,
                          bike: bike,
                          owned: owned,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One guide: when, what is needed, the figures from the manual of the
/// account's bike ([sheet], N.163), the steps, the care to take, the
/// video chosen for its model ([videos], N.164), a YouTube search for
/// more on [bike] and where to buy what it needs (N.202).
class const MaintenanceGuidePage({
  required final MaintenanceGuide guide,
  final String? bike,
  final BikeCareSheet? sheet,
  final List<GuideVideo> videos = const [],
  super.key,
}) extends StatelessWidget {
  Future<void> _watch(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.guideCouldNotOpen;
    final url = videoSearchUrl(guide, bike: bike, language: context.language);
    if (!await openAd(url)) showMessage(messenger, failed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final text = guideText(guide, language: context.language);
    final theme = Theme.of(context);
    const gap = SizedBox(height: 12);
    final figures = careFacts(
      sheet,
      items: guideCareItems(guide),
      language: context.language,
    );
    final manual = manualLink(sheet);
    final eClutch = eClutchNotes(guide, sheet, language: context.language);
    final video = guideVideo(videos, guide, language: context.language);
    return Scaffold(
      appBar: AppBar(leading: const PageBackButton(), title: Text(text.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SectionCard(title: strings.guideWhen, children: [Text(text.when)]),
          gap,
          SectionCard(title: strings.guideTools, children: [Text(text.tools)]),
          gap,
          if (figures.isNotEmpty || manual != null) ...[
            SectionCard(
              title: strings.guideYourBike,
              footnote: strings.careSheetNote,
              children: [
                for (final (i, (label, value)) in figures.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  FactRow(label, value),
                ],
                if (manual != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ManualButton(manual: manual),
                  ),
              ],
            ),
            gap,
          ],
          // The video first when there is one: watch it, then follow the
          // steps (N.166).
          if (video != null) ...[
            SectionCard(
              title: strings.guideVideos,
              footnote: strings.guideVideosNote,
              children: [
                GuideVideoCard(
                  video: video,
                  onMoreVideos: () => unawaited(_watch(context)),
                ),
              ],
            ),
            gap,
          ],
          SectionCard(
            title: strings.guideSteps,
            children: [
              for (final (i, step) in text.steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${i + 1}.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(child: Text(step)),
                    ],
                  ),
                ),
            ],
          ),
          gap,
          SectionCard(
            title: strings.guideCaution,
            children: [
              BulletLine(text.caution, icon: Icons.warning_amber_rounded),
            ],
          ),
          // The E-Clutch's own care, from its manual (N.168).
          if (eClutch.isNotEmpty) ...[
            gap,
            SectionCard(
              title: strings.guideEClutch,
              children: [
                for (final note in eClutch)
                  BulletLine(note, icon: Icons.settings_outlined),
              ],
            ),
          ],
          if (video == null) ...[
            gap,
            SectionCard(
              title: strings.guideVideos,
              footnote: strings.guideVideosNote,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    onPressed: () => unawaited(_watch(context)),
                    icon: const Icon(Icons.play_circle_outline),
                    label: Text(strings.guideWatchVideos),
                  ),
                ),
              ],
            ),
          ],
          gap,
          _GuideShops(guide: guide, bike: bike),
        ],
      ),
    );
  }
}

/// "Onde comprar" (N.202): the shops for the guide, the most trusted
/// first, each opened outside the app.
class const _GuideShops({
  required final MaintenanceGuide guide,
  final String? bike,
}) extends StatelessWidget {
  Future<void> _open(BuildContext context, GuideShop shop) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.guideShopCouldNotOpen;
    final url = shopUrl(
      shop,
      guide: guide,
      bike: bike,
      language: context.language,
    );
    if (!await openAd(url)) showMessage(messenger, failed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final primary = Theme.of(context).colorScheme.primary;
    return SectionCard(
      title: strings.guideShops,
      footnote: strings.guideShopsNote,
      children: [
        for (final (i, shop) in shopsFor(guide).indexed) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            // The kind of shop, so the order of trust shows; the dealer,
            // the one recommended, alone in the primary colour.
            leading: Icon(
              shopIcon(shop),
              color: shop == .dealer ? primary : null,
            ),
            title: Text(shopText(shop, language: language).name),
            subtitle: Text(shopText(shop, language: language).note),
            // The dealer opens a map, the others their site.
            trailing: Icon(
              shop == .dealer ? Icons.map_outlined : Icons.open_in_new,
              size: 20,
            ),
            onTap: () => unawaited(_open(context, shop)),
          ),
        ],
      ],
    );
  }
}

/// The kind of [shop] (N.202): the brand's own, a specialist, one that
/// ships from abroad, the price-first one.
IconData shopIcon(GuideShop shop) => switch (shop) {
  .dealer => Icons.verified_outlined,
  .louis || .motea || .motocard => Icons.storefront_outlined,
  .sportsBikeShop => Icons.local_shipping_outlined,
  .motardinn => Icons.sell_outlined,
};

/// The icon of a guide in the list.
IconData guideIcon(MaintenanceGuide guide) => switch (guide) {
  .chain => Icons.link,
  .oil => Icons.oil_barrel_outlined,
  .tyres => Icons.tire_repair,
  .brakes => Icons.album_outlined,
  .coolant => Icons.water_drop_outlined,
  .battery => Icons.battery_charging_full,
  .airFilter => Icons.air,
  .service => Icons.build_outlined,
  .valves => Icons.tune,
};
