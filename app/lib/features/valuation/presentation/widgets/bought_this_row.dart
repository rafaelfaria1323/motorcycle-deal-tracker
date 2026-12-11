import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/owned_bike.dart';
import '../cubit/owned_bikes_cubit.dart';
import 'owned_bike_form.dart';

/// "Comprou esta mota?" on the ad's Negociar (N.67): keeps the bike in "A minha
/// mota" with what was paid; once kept, opens that page. Only for an
/// account and an ad of a catalog model (the value needs the model). The
/// last row of "Preparar a compra" (N.216).
class const BoughtThisRow({required final Listing listing, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final session = getIt<SessionCubit>().state;
    if (!session.signedIn || listing.motorcycleId == null) {
      return const SizedBox.shrink();
    }
    final cubit = getIt<OwnedBikesCubit>();
    if (cubit.state.status == .initial) cubit.load();
    return BlocBuilder<OwnedBikesCubit, OwnedBikesState>(
      bloc: cubit,
      builder: (context, state) {
        final kept = state.boughtFrom(listing.id);
        final strings = context.strings;
        return kept == null
            ? ToolRow(
                icon: Icons.key_outlined,
                title: strings.boughtThis,
                subtitle: Text(strings.boughtThisHint),
                onTap: () => unawaited(_buy(context, listing)),
              )
            : ToolRow(
                icon: Icons.key,
                title: strings.boughtThisKept,
                subtitle: Text(strings.boughtThisKeptHint),
                onTap: () => unawaited(context.push(AppRoutes.myBike)),
              );
      },
    );
  }
}

Future<void> _buy(BuildContext context, Listing listing) async {
  final strings = context.strings;
  final messenger = ScaffoldMessenger.of(context);
  final id = listing.motorcycleId!;
  final asking = listing.askingPrice;
  final now = DateTime.now();
  final eClutchFrom = await eClutchModels();
  if (!context.mounted) return;
  final bike = await showOwnedBikeForm(
    context,
    model: (id: id, name: '${listing.brand} ${listing.model}'),
    listingId: listing.id,
    eClutchFrom: eClutchFrom,
    initial: OwnedBikeDraft(
      motorcycleId: id,
      listingId: listing.id,
      year: listing.year ?? now.year,
      pricePaid: asking?.round(),
      mileageAtPurchase: listing.mileage,
      boughtOn: DateTime(now.year, now.month, now.day),
      // An ad that names the E-Clutch (N.168): on, when its model and
      // year can have it.
      eClutch: listing.eClutch,
    ),
  );
  if (bike == null) return;
  final saved = await getIt<OwnedBikesCubit>().add(bike);
  showMessage(
    messenger,
    saved ? strings.myBikeSaved : strings.couldNotSaveTryAgain,
  );
}

/// Asks "Comprou esta mota?" by itself, from the push sent when a visited
/// favourite's ad came down (N.233): the form, filled in from the ad,
/// unless the account kept a bike from this ad already, or has no account
/// or the ad no catalog model (as [BoughtThisRow]).
Future<void> askBoughtThis(BuildContext context, Listing listing) async {
  if (!getIt<SessionCubit>().state.signedIn || listing.motorcycleId == null) {
    return;
  }
  final cubit = getIt<OwnedBikesCubit>();
  if (cubit.state.status != .success) await cubit.load();
  if (!context.mounted || cubit.state.status != .success) return;
  if (cubit.state.boughtFrom(listing.id) != null) return;
  await _buy(context, listing);
}
