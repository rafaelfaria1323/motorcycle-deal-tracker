import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

class const PageIntro({
  required final String title,
  required final String description,
  final String? eyebrow,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow case final eyebrow?) ...[
          Row(
            children: [
              SizedBox(
                width: 20,
                child: Divider(color: scheme.primary, thickness: 2),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  eyebrow.toUpperCase(),
                  style: AppTheme.eyebrow(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: 36,
              height: 1.05,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
