import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../usage/domain/usage_feature.dart';
import '../../../usage/presentation/count_use.dart';
import '../../domain/entities/districts.dart';
import '../../domain/entities/rider_profile.dart';
import '../cubit/first_minute_cubit.dart';
import '../first_minute_text.dart';

/// The first minute on Ofertas (N.194): licence, budget and district, then
/// the best deals for them at once, from the ads already collected.
class const FirstMinuteCard({
  required final FirstMinuteCubit cubit,
  required final bool hasA1Models,
  super.key,
}) extends StatefulWidget {
  @override
  State<FirstMinuteCard> createState() => _FirstMinuteCardState();
}

class _FirstMinuteCardState extends State<FirstMinuteCard> {
  RiderLicence? _licence;
  int? _budget;
  String? _district;

  /// An A1 licence with no model up to 125 cc to show.
  bool get _noA1 => _licence == .a1 && !widget.hasA1Models;

  void _show() {
    final licence = _licence;
    if (licence == null) return;
    countUse(UsageFeature.firstMinute);
    unawaited(
      widget.cubit.answer(
        RiderProfile(licence: licence, budget: _budget, district: _district),
      ),
    );
  }

  void _chooseModels() {
    final cubit = widget.cubit;
    unawaited(context.push<void>(AppRoutes.models).then((_) => cubit.load()));
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return SectionCard(
      title: strings.firstMinuteTitle,
      children: [
        Text(strings.firstMinuteIntro),
        const SizedBox(height: 16),
        Text(strings.firstMinuteLicence, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<RiderLicence>(
          segments: [
            for (final licence in RiderLicence.values)
              ButtonSegment(value: licence, label: Text(licenceLabel(licence))),
          ],
          selected: {?_licence},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              setState(() => _licence = selection.firstOrNull),
        ),
        const SizedBox(height: 6),
        Text(
          _noA1 ? strings.firstMinuteNoA1 : strings.firstMinuteLicenceHelp,
          style: muted,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int?>(
          initialValue: _budget,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: strings.firstMinuteBudget,
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final budget in [null, ...RiderProfile.budgets])
              DropdownMenuItem(
                value: budget,
                child: Text(budgetLabel(budget, language: context.language)),
              ),
          ],
          onChanged: (value) => setState(() => _budget = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          initialValue: _district,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: strings.district,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(strings.firstMinuteWholeCountry),
            ),
            for (final district in portugueseDistricts)
              DropdownMenuItem(value: district, child: Text(district)),
          ],
          onChanged: (value) => setState(() => _district = value),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_noA1)
              FilledButton(
                onPressed: _chooseModels,
                child: Text(strings.chooseModels),
              )
            else
              FilledButton(
                onPressed: _licence == null ? null : _show,
                child: Text(strings.firstMinuteShow),
              ),
            TextButton(
              onPressed: () => unawaited(widget.cubit.skip()),
              child: Text(strings.firstMinuteNotNow),
            ),
          ],
        ),
      ],
    );
  }
}
