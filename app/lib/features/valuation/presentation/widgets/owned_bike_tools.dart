import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../../listings/presentation/recall_text.dart';
import '../../../listings/presentation/widgets/recalls_row.dart';
import '../../domain/entities/owned_bike.dart';
import '../owned_bike_text.dart';
import 'care_sheet_section.dart';

/// The end of a bike's card in "A minha mota" (N.221): what was three
/// buttons, a folded section, a month-by-month list and the recalls,
/// now a line each, as the ad's tools are (N.216): the maintenance page
/// and the guides, the manual's figures and the recalls (sheets), the
/// value month by month (a sheet, its latest month on the line) and the
/// sale's page. A line hides when it has nothing.
class const OwnedBikeTools({
  required final OwnedBike bike,
  required final List<RecallLine> recalls,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final months = monthlyValueLines(bike.values, language: context.language);
    return Column(
      children: [
        // The jobs' bars and the service log (N.208).
        ToolRow(
          icon: Icons.event_note_outlined,
          title: strings.maintenanceOpen,
          onTap: () => unawaited(context.push(AppRoutes.bikeServices(bike.id))),
        ),
        ToolRow(
          icon: Icons.build_outlined,
          title: strings.maintenanceGuides,
          subtitle: Text(strings.maintenanceGuidesSubtitle),
          onTap: () => unawaited(
            context.push(
              AppRoutes.maintenanceGuides(bike: bike.name, owned: bike.id),
            ),
          ),
        ),
        // The figures from its owner's manual (N.163).
        CareSheetRow(sheet: bike.careSheet),
        if (recalls.isNotEmpty) RecallsRow(lines: recalls, kind: .applying),
        if (months.isNotEmpty)
          ToolRow(
            icon: Icons.show_chart,
            title: strings.myBikeValueByMonth,
            subtitle: Text(months.first),
            onTap: () => unawaited(
              showToolSheet(
                context,
                title: strings.myBikeValueByMonth,
                builder: (context) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in months)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(line),
                      ),
                  ],
                ),
              ),
            ),
          ),
        // The sale, step by step (N.198).
        ToolRow(
          icon: Icons.sell_outlined,
          title: strings.sellAction,
          onTap: () => unawaited(context.push(AppRoutes.sellBike(bike.id))),
        ),
      ],
    );
  }
}
