import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../listings/domain/entities/listing_sort.dart';
import '../../../listings/presentation/cubit/listings_cubit.dart';
import '../../domain/entities/owned_bike.dart';
import '../bike_value_text.dart';
import '../sale_text.dart';

/// "Preparar a venda" on the sale page (N.219): what was a card each, one
/// line each that opens it in a sheet, as on Negociar (N.216): the photos
/// and papers to tick off, the ad's text and the history to copy, and
/// what the bike's value buys with a little more ([value] null hides it).
/// The ticks live here while the page is open, so each line counts them.
class const SaleToolsCard({
  required final OwnedBike bike,
  required final String adText,
  final String? history,
  final double? value,
  super.key,
}) extends StatefulWidget {
  @override
  State<SaleToolsCard> createState() => _SaleToolsCardState();
}

class _SaleToolsCardState extends State<SaleToolsCard> {
  final _photos = <int>{};
  final _papers = <int>{};

  void _openChecklist(String title, List<String> items, Set<int> done) =>
      unawaited(
        showToolSheet(
          context,
          title: title,
          builder: (context) => StatefulBuilder(
            builder: (context, setSheet) => Column(
              children: [
                for (final (i, item) in items.indexed)
                  CheckboxListTile(
                    value: done.contains(i),
                    onChanged: (checked) {
                      void toggle() =>
                          (checked ?? false) ? done.add(i) : done.remove(i);
                      setSheet(toggle);
                      if (mounted) setState(() {});
                    },
                    title: Text(item),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
              ],
            ),
          ),
        ),
      );

  void _openText({
    required String title,
    required String note,
    required String copyLabel,
    required String copied,
    required String text,
  }) => unawaited(
    showToolSheet(
      context,
      title: title,
      footnote: note,
      builder: (context) =>
          _CopyBox(text: text, copyLabel: copyLabel, copied: copied),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final photos = salePhotoChecklist(language: language);
    final papers = saleDocumentChecklist(language: language);
    final history = widget.history;
    final value = widget.value;
    return SectionCard(
      title: strings.sellToolsTitle,
      children: [
        ToolRow(
          icon: Icons.photo_camera_outlined,
          title: strings.sellPhotosTitle,
          subtitle: Text(
            saleChecklistLine(
              _photos.length,
              photos.length,
              language: language,
            ),
          ),
          onTap: () => _openChecklist(strings.sellPhotosTitle, photos, _photos),
        ),
        ToolRow(
          icon: Icons.description_outlined,
          title: strings.sellDocumentsTitle,
          subtitle: Text(
            saleChecklistLine(
              _papers.length,
              papers.length,
              language: language,
            ),
          ),
          onTap: () =>
              _openChecklist(strings.sellDocumentsTitle, papers, _papers),
        ),
        ToolRow(
          icon: Icons.campaign_outlined,
          title: strings.sellAdTitle,
          subtitle: Text(strings.sellAdRowLine),
          onTap: () => _openText(
            title: strings.sellAdTitle,
            note: strings.sellAdNote,
            copyLabel: strings.sellAdCopy,
            copied: strings.sellAdCopied,
            text: widget.adText,
          ),
        ),
        if (history != null)
          ToolRow(
            icon: Icons.history,
            title: strings.sellHistoryTitle,
            subtitle: Text(strings.sellHistoryRowLine),
            onTap: () => _openText(
              title: strings.sellHistoryTitle,
              note: strings.sellHistoryNote,
              copyLabel: strings.sellHistoryCopy,
              copied: strings.sellHistoryCopied,
              text: history,
            ),
          ),
        if (value != null)
          ToolRow(
            icon: Icons.swap_horiz,
            title: strings.sellUpgradeTitle,
            subtitle: Text(strings.sellUpgradeRowLine),
            onTap: () => unawaited(
              showToolSheet(
                context,
                title: strings.sellUpgradeTitle,
                footnote: strings.sellUpgradeNote,
                builder: (context) => _Upgrade(bike: widget.bike, value: value),
              ),
            ),
          ),
      ],
    );
  }
}

/// A text to copy: the ad, or the service history for a buyer (N.210).
class const _CopyBox({
  required final String text,
  required final String copyLabel,
  required final String copied,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: SelectableText(text),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: text));
          showMessage(messenger, copied);
        },
        icon: const Icon(Icons.copy_outlined),
        label: Text(copyLabel),
      ),
    ],
  );
}

/// "Trocar por outra": what the bike's value buys with a little more, as
/// Ofertas filtered to it, the best deals first. Closes its sheet first.
class const _Upgrade({
  required final OwnedBike bike,
  required final double value,
}) extends StatefulWidget {
  @override
  State<_Upgrade> createState() => _UpgradeState();
}

class _UpgradeState extends State<_Upgrade> {
  int _extra = upgradeExtras[1];

  Future<void> _open() async {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    final listings = getIt<ListingsCubit>();
    if (listings.state.status == .initial) await listings.load();
    unawaited(
      listings.applyFilters(
        upgradeFilters(widget.bike, widget.value, _extra),
        sort: ListingSort.dealScoreDesc,
      ),
    );
    router.go(AppRoutes.deals);
  }

  @override
  Widget build(BuildContext context) {
    final language = context.language;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.strings.sellUpgradeIntro),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final extra in upgradeExtras)
              ChoiceChip(
                label: Text(signedPrice(extra.toDouble(), language: language)),
                selected: extra == _extra,
                onSelected: (_) => setState(() => _extra = extra),
              ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => unawaited(_open()),
          icon: const Icon(Icons.search),
          label: Text(
            upgradeButtonText(
              widget.bike,
              widget.value,
              _extra,
              language: language,
            ),
          ),
        ),
      ],
    );
  }
}
