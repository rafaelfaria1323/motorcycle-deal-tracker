import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/localization/localizations.dart';
import '../maintenance_text.dart';

/// One job in A minha mota (N.177, N.208): its name and what is left (km
/// or time, whichever comes first), a bar of the interval already gone
/// (amber in its last tenth, red when due), when it falls due and its
/// rough cost, then "Como fazer" under it. With [onLog] (the maintenance
/// page), also when it was last logged and "Registar".
class const MaintenanceBar({
  required final MaintenanceDue due,
  required final VoidCallback onHowTo,
  final VoidCallback? onLog,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final language = context.language;
    final muted = theme.colorScheme.onSurfaceVariant;
    final soon = maintenanceSoon(due);
    final tone = maintenanceIsDue(due)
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
              // At most half the row, wrapping, so enlarged text leaves
              // the name room (N.208).
              Flexible(
                child: Text(
                  left,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: soon ? tone : muted,
                    fontWeight: soon ? FontWeight.w600 : null,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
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
          ),
          const SizedBox(height: 4),
          Text(
            maintenanceDetailText(due, language: language),
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          if (onLog != null)
            Text(
              maintenanceLastText(due, language: language),
              style: theme.textTheme.bodySmall?.copyWith(
                color: muted,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          Wrap(
            spacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onLog case final log?)
                TextButton.icon(
                  onPressed: log,
                  style: _compact,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(context.strings.maintenanceLogIt),
                ),
              TextButton(
                onPressed: onHowTo,
                style: _compact,
                child: Text(context.strings.guideHowTo),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final _compact = TextButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
  minimumSize: const Size(0, 36),
  tapTargetSize: MaterialTapTargetSize.padded,
);
