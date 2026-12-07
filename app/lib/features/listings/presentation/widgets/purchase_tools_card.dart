import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../market/presentation/widgets/price_drop_outlook_row.dart';
import '../../../valuation/presentation/widgets/bought_this_row.dart';
import '../../../valuation/presentation/widgets/financing_row.dart';
import '../../domain/entities/listing.dart';
import 'seller_message_row.dart';
import 'trip_row.dart';

/// "Preparar a compra" on Negociar (N.216): the tools around the offer,
/// one line each that opens it, instead of a card each: wait or buy now,
/// the trip, the message to the seller, instalments and "Comprou esta mota?".
/// Each row hides itself as its card did; the card only shows when one of
/// them can (the trip and the outlook load later, so they don't count).
class const PurchaseToolsCard({required final Listing listing, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final canBuy =
        getIt<SessionCubit>().state.signedIn && listing.motorcycleId != null;
    if (listing.isRemoved && listing.askingPrice == null && !canBuy) {
      return const SizedBox.shrink();
    }
    return SectionCard(
      title: context.strings.purchaseToolsTitle,
      children: [
        PriceDropOutlookRow(listing: listing),
        TripRow(listing: listing),
        SellerMessageRow(listing: listing),
        FinancingRow(key: ValueKey(listing.id), listing: listing),
        BoughtThisRow(listing: listing),
      ],
    );
  }
}
