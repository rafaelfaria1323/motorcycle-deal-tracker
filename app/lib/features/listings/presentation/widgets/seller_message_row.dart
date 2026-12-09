import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../domain/entities/listing.dart';
import '../../../market/domain/entities/market_behaviour.dart';
import '../../../market/domain/repositories/market_behaviour_repository.dart';
import '../ai_message_text.dart';
import '../offer_text.dart';
import '../seller_message_text.dart';
import 'seller_message_sheet.dart';
import '../../../../core/localization/localizations.dart';

/// "Mensagem para o vendedor": a first message with the questions the ad
/// leaves open, optionally with the suggested opening offer, copied with
/// one tap, or written by Gemini (N.226). Hidden for removed listings. One
/// row of "Preparar a compra" (N.216); the message opens in a sheet.
class const SellerMessageRow({required final Listing listing, super.key})
    extends StatefulWidget {
  @override
  State<SellerMessageRow> createState() => _SellerMessageRowState();
}

class _SellerMessageRowState extends State<SellerMessageRow> {
  // The suggestion, asked once the language can be read.
  var _asked = false;
  OfferSuggestion? _loaded;

  Future<OfferSuggestion?> _loadOffer(AppLanguage messageLanguage) async {
    final listing = widget.listing;
    // The same suggestion as "Quanto oferecer".
    if (suggestOffer(listing, language: messageLanguage) == null) return null;
    final id = listing.motorcycleId;
    MarketBehaviour? market;
    if (id != null) {
      try {
        market = await getIt<MarketBehaviourRepository>().getForModel(id);
      } catch (_) {
        // Without the model's figures the suggestion still works.
      }
    }
    return suggestOffer(
      listing,
      market: market,
      daysListed: daysOnSale(listing),
      language: messageLanguage,
    );
  }

  // Not in initState: the language is an inherited widget.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    unawaited(
      _loadOffer(context.language).then((offer) {
        if (mounted) setState(() => _loaded = offer);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    if (listing.isRemoved) return const SizedBox.shrink();
    final strings = context.strings;
    return ToolRow(
      icon: Icons.chat_bubble_outline,
      title: strings.messageToSeller,
      subtitle: Text(strings.messageToSellerHint),
      onTap: () => unawaited(
        showAppSheet<void>(
          context: context,
          builder: (context) =>
              _SellerMessageSheet(listing: listing, offer: _loaded),
        ),
      ),
    );
  }
}

/// The sheet: the switch that adds the opening offer and the text to
/// select, with "Copiar" pinned at the bottom and, for an ad the app
/// follows, "Escrever com IA" beside it (N.226), which has Gemini write
/// the same message, with the same offer, in the language one picks.
class const _SellerMessageSheet({
  required final Listing listing,
  required final OfferSuggestion? offer,
}) extends StatefulWidget {
  @override
  State<_SellerMessageSheet> createState() => _SellerMessageSheetState();
}

class _SellerMessageSheetState extends State<_SellerMessageSheet> {
  bool _withOffer = false;

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final offer = widget.offer;
    final amount = _withOffer ? offer?.opening : null;
    final language = context.language;
    final message = sellerMessage(listing, offer: amount, language: language);
    final strings = context.strings;
    final theme = Theme.of(context);
    return AppSheet(
      title: Text(strings.messageToSeller),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (offer != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                strings.includeOfferOf(
                  price: Formatters.price(offer.opening, language: language),
                ),
              ),
              value: _withOffer,
              onChanged: (value) => setState(() => _withOffer = value),
            ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(message),
          ),
        ],
      ),
      actions: [
        // A typed-in ad isn't in the database, so Gemini can't read it.
        if (!listing.isTyped)
          TextButton.icon(
            onPressed: () => unawaited(
              showSellerMessageSheet(
                context,
                listing: listing,
                choices: [
                  firstMessageChoice(
                    listing,
                    offer: amount,
                    language: language,
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.edit_note, size: 18),
            label: Text(strings.writeWithAi),
          ),
        FilledButton.icon(
          onPressed: () => copyMessage(context, message),
          icon: const Icon(Icons.copy, size: 18),
          label: Text(strings.sellerMessageCopy),
        ),
      ],
    );
  }
}
