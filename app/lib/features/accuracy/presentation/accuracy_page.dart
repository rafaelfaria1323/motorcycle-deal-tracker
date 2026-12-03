import 'package:material_ui/material_ui.dart';

import '../../../app/di/injection.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/localization/localizations.dart';
import '../../../core/widgets/page_back_button.dart';
import '../../../core/widgets/state_message.dart';
import '../domain/estimate_accuracy.dart';
import '../domain/estimate_accuracy_repository.dart';
import 'accuracy_text.dart';

/// "Quão certas são as estimativas" (N.197), from Mais, with or without an
/// account: how far the last asking prices of last month's likely sales
/// sat from our estimates, month by month, and what that leaves out.
/// Reads only `estimate_accuracy`'s few rows, refreshed by the database.
class const AccuracyPage({super.key}) extends StatefulWidget {
  @override
  State<AccuracyPage> createState() => _AccuracyPageState();
}

class _AccuracyPageState extends State<AccuracyPage> {
  late Future<List<EstimateAccuracy>> _months = _load();

  Future<List<EstimateAccuracy>> _load() =>
      getIt<EstimateAccuracyRepository>().months();

  void _reload() => setState(() => _months = _load());

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(strings.accuracyTitle),
      ),
      body: FutureBuilder<List<EstimateAccuracy>>(
        future: _months,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StateMessage(
              icon: Icons.error_outline,
              title: strings.couldNotLoad,
              message: strings.checkYourConnectionAndTryAgain,
              actionLabel: strings.retry,
              onAction: _reload,
            );
          }
          final months = snapshot.data;
          if (months == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final today = DateTime.now();
          final language = context.language;
          final text = Theme.of(context).textTheme;
          final summary = accuracySummary(
            accuracyHeadlineMonth(months, today),
            language: language,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text(summary.first, style: text.titleMedium),
              for (final line in summary.skip(1)) ...[
                const SizedBox(height: 8),
                Text(line),
              ],
              const SizedBox(height: 16),
              Text(
                strings.accuracyIntro,
                style: text.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (months.isNotEmpty) ...[
                _Header(strings.accuracyHistory),
                for (final month in months)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      accuracyMonthLine(month, today, language: language),
                    ),
                  ),
              ],
              _Header(strings.accuracyLimitsTitle),
              for (final limit in [
                strings.accuracyLimitAsking,
                strings.accuracyLimitSale,
                strings.accuracyLimitLeftOut,
                strings.accuracyLimitDay,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(limit),
                ),
            ],
          );
        },
      ),
    );
  }
}

class const _Header(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: AppTheme.groupLabel(context)),
    ),
  );
}
