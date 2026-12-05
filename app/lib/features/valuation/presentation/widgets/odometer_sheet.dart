import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../owned_bike_text.dart';

/// "Atualizar km" (N.206): the km the bike's odometer shows today. Gives
/// them, or null when cancelled. [atPurchase], the km it was bought
/// with, is the least it takes. The field starts empty: an estimate kept
/// unchanged would pass for a reading.
Future<int?> showOdometerSheet(BuildContext context, {int? atPurchase}) =>
    showAppSheet<int>(
      context: context,
      builder: (_) => _OdometerSheet(atPurchase: atPurchase),
    );

class const _OdometerSheet({required final int? atPurchase})
    extends StatefulWidget {
  @override
  State<_OdometerSheet> createState() => _OdometerSheetState();
}

class _OdometerSheetState extends State<_OdometerSheet> {
  final _km = TextEditingController();
  OdometerProblem? _problem;

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  void _save() {
    final typed = parseOdometer(_km.text, atPurchase: widget.atPurchase);
    if (typed.km case final km?) {
      Navigator.of(context).pop(km);
    } else {
      setState(() => _problem = typed.problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final error = switch (_problem) {
      null => null,
      OdometerProblem.invalid => strings.myBikeOdometerInvalid,
      OdometerProblem.belowPurchase => strings.myBikeOdometerBelowPurchase(
        mileage: Formatters.mileage(widget.atPurchase ?? 0, language: language),
      ),
    };
    final theme = Theme.of(context);
    return AppSheet(
      title: Text(strings.myBikeOdometerAction),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.myBikeOdometerHint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _km,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
                decoration: InputDecoration(
                  labelText: strings.myBikeOdometerField,
                  suffixText: 'km',
                  errorText: error,
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(strings.save)),
      ],
    );
  }
}
