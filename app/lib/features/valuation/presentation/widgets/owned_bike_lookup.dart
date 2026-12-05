import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/state_message.dart';
import '../../domain/entities/owned_bike.dart';
import '../cubit/owned_bikes_cubit.dart';

/// A page of one of the account's bikes ([owned], its id): a spinner
/// while the bikes load, "not found" when it is not one of them, else
/// [builder] with it (the sale page, the maintenance page, N.208).
class const OwnedBikeLookup({
  required final OwnedBikesCubit cubit,
  required final String owned,
  required final Widget Function(BuildContext context, OwnedBike bike) builder,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<OwnedBikesCubit, OwnedBikesState>(
        bloc: cubit,
        builder: (context, state) {
          if (state.byId(owned) case final bike?) return builder(context, bike);
          if (state.status == .initial || state.status == .loading) {
            return const Center(child: CircularProgressIndicator());
          }
          final strings = context.strings;
          return StateMessage(
            icon: Icons.two_wheeler_outlined,
            title: strings.sellBikeNotFound,
            message: strings.sellBikeNotFoundMessage,
          );
        },
      );
}
