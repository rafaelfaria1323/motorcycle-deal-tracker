import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../comparable_years.dart';

/// "Comparar com anúncios de" (N.108): the first and last years of the
/// comparables, each optional, between [first] and [last].
class const ComparableYearsFields({
  required final TextEditingController from,
  required final TextEditingController to,
  required final int first,
  required final int last,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.comparableYearsTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: from,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.comparableFromYear,
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
                // Both years' error, under the first.
                validator: (_) =>
                    parseComparableYears(
                          from.text,
                          to.text,
                          first: first,
                          last: last,
                        ) ==
                        null
                    ? strings.comparableYearsInvalid(first: first, last: last)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: to,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.comparableToYear,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          strings.comparableYearsHelp,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
