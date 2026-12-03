import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../owned_bike_text.dart';

/// One job of the maker's schedule in A minha mota (N.177): its name and
/// the km left, a bar of the interval already ridden (amber in its last
/// tenth, red when due), when it falls due and its rough cost, then
/// "Como fazer" under it.
class const MaintenanceBar({
  required final MaintenanceDue due,
  required final VoidCallback onHowTo,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final language = context.language;
    final muted = theme.colorScheme.onSurfaceVariant;
    final soon = maintenanceSoon(due);
    final tone = due.inKm == 0
        ? colors.negative
        : soon
        ? colors.scoreInteresting
        : colors.positive;
    final name = maintenanceName(due, language: language);
    final left = maintenanceLeftText(due, language: language);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
              const SizedBox(width: 12),
              Text(
                left,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: soon ? tone : muted,
                  fontWeight: soon ? FontWeight.w600 : null,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: maintenanceProgress(due),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: tone,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            semanticsLabel: name,
            semanticsValue: left,
          ),
          const SizedBox(height: 4),
          Text(
            maintenanceDetailText(due, language: language),
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          TextButton(
            onPressed: onHowTo,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(context.strings.guideHowTo),
          ),
        ],
      ),
    );
  }
}
