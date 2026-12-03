import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/section_card.dart';
import '../listing_detail_text.dart';

/// A titled card of label/value rows ("A mota", "O anúncio", "Ficha
/// técnica"), with an optional footnote.
class const FactsCard({
  required final String title,
  required final List<Fact> facts,
  final String? footnote,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      footnote: footnote,
      children: [
        for (final (i, (label, value)) in facts.indexed) ...[
          if (i > 0) const Divider(height: 1),
          FactRow(label, value),
        ],
      ],
    );
  }
}

/// One label/value row of a [FactsCard], also used inside other cards.
class const FactRow(
  final String label,
  final String value, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Expanded, not Flexible: every value starts at the same line,
          // also one that wraps onto a second line.
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
