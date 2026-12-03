import 'package:material_ui/material_ui.dart';

/// A page's opening: a large heading when the bar doesn't name the page,
/// then a muted line on what the page does. Pages whose bar already names
/// them leave the heading out, so the name is said once (N.181, N.182).
class const PageIntro({
  required final String description,
  final String? title,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title case final title?) ...[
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
        ],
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
