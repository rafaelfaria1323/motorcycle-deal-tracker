import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/show_message.dart';
import '../../domain/entities/owned_bike.dart';
import '../cubit/owned_bikes_cubit.dart';
import '../handover_text.dart';

/// "Depois da compra" on a bike's card in "A minha mota" (N.213): how many
/// points are done and the registration's deadline, in the negative colour
/// when it is near or past; opens the points. Shown for the first
/// [handoverShownDays] after the purchase, until every point is done.
class const HandoverTile({
  required final OwnedBike bike,
  required final DateTime today,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (!handoverShown(bike, today: today)) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final near = handoverDeadlineNear(bike, today: today);
    // A row of the card, as its other lines: no card in the card.
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.assignment_turned_in_outlined),
        title: Text(context.strings.handoverTitle),
        subtitle: Text(
          handoverSummary(bike, today: today, language: context.language),
          style: near
              ? theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.of(context).negative,
                )
              : null,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => unawaited(
          showAppSheet<void>(
            context: context,
            builder: (_) => _HandoverSheet(bikeId: bike.id),
          ),
        ),
      ),
    );
  }
}

class const _HandoverSheet({required final String bikeId})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<OwnedBikesCubit, OwnedBikesState>(
        bloc: getIt<OwnedBikesCubit>(),
        builder: (context, state) {
          final bike = state.byId(bikeId);
          final theme = Theme.of(context);
          return AppSheet(
            title: Text(context.strings.handoverTitle),
            content: bike == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.strings.handoverIntro,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      for (final section in handoverChecklist(
                        bike,
                        language: context.language,
                      )) ...[
                        const SizedBox(height: 16),
                        Text(
                          section.title,
                          style: AppTheme.groupLabel(context),
                        ),
                        for (final item in section.items)
                          _HandoverRow(
                            bikeId: bikeId,
                            item: item,
                            done: bike.handoverDone.contains(item.key),
                          ),
                      ],
                    ],
                  ),
          );
        },
      );
}

class const _HandoverRow({
  required final String bikeId,
  required final HandoverItem item,
  required final bool done,
}) extends StatelessWidget {
  Future<void> _toggle(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    final saved = await getIt<OwnedBikesCubit>().setHandoverItem(
      bikeId,
      item.key,
      done: !done,
    );
    if (!saved) showMessage(messenger, strings.couldNotSaveTryAgain);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.of(context).positive,
      value: done,
      onChanged: (_) => unawaited(_toggle(context)),
      title: Text(item.title),
      subtitle: Text(
        item.hint,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
