import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../cubit/owned_bikes_cubit.dart';
import '../maintenance_guide_text.dart';
import '../pages/maintenance_guides_page.dart';

/// A guide opened for one of the account's bikes ([owned], its id): its
/// manual's figures and its model's video follow [OwnedBikesCubit], which
/// it loads when nothing has yet (N.167). That happens when the app opens
/// straight on the guide: a link, or the phone restoring the last page.
class const OwnedBikeGuide({
  required final MaintenanceGuide guide,
  required final String owned,
  final String? bike,
  super.key,
}) extends StatefulWidget {
  @override
  State<OwnedBikeGuide> createState() => _OwnedBikeGuideState();
}

class _OwnedBikeGuideState extends State<OwnedBikeGuide> {
  final _cubit = getIt<OwnedBikesCubit>();

  @override
  void initState() {
    super.initState();
    if (_cubit.state.status == .initial) unawaited(_cubit.load());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OwnedBikesCubit, OwnedBikesState>(
      bloc: _cubit,
      builder: (context, state) {
        final ownedBike = state.byId(widget.owned);
        return MaintenanceGuidePage(
          guide: widget.guide,
          bike: widget.bike,
          sheet: ownedBike?.careSheet,
          videos: ownedBike?.videos ?? const [],
        );
      },
    );
  }
}
