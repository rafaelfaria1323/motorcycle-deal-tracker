import 'package:material_ui/material_ui.dart';

import '../../../app/di/injection.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/localization/localizations.dart';
import '../../../core/widgets/page_back_button.dart';
import '../../../core/widgets/state_message.dart';
import '../domain/usage_report.dart';
import '../domain/usage_repository.dart';
import 'usage_text.dart';

/// "Utilização" (admins, from Mais; 16.6, N.193): the accounts and how
/// many were active, the sessions per day over 30 days and each screen
/// or tool's uses, most used first. Counts only, kept by the database.
class const UsagePage({super.key}) extends StatefulWidget {
  @override
  State<UsagePage> createState() => _UsagePageState();
}

class _UsagePageState extends State<UsagePage> {
  late Future<UsageReport> _report = getIt<UsageRepository>().report();

  void _reload() => setState(() => _report = getIt<UsageRepository>().report());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(context.strings.usage),
      ),
      body: FutureBuilder<UsageReport>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StateMessage(
              icon: Icons.error_outline,
              title: context.strings.couldNotLoad,
              message: context.strings.checkYourConnectionAndTryAgain,
              actionLabel: context.strings.retry,
              onAction: _reload,
            );
          }
          final report = snapshot.data;
          if (report == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _report;
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _Header(context.strings.usageAccounts),
                _Figure(context.strings.usageAccounts, report.accounts),
                _Figure(context.strings.usageActive7, report.active7),
                _Figure(context.strings.usageActive30, report.active30),
                _Figure(context.strings.usageVisitors30, report.visitors30),
                _Header(context.strings.usageDaily),
                _DailyBars(report),
                _Header(context.strings.usageFeatures),
                if (report.features.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(context.strings.usageEmpty),
                  ),
                for (final uses in report.features)
                  ListTile(
                    title: Text(
                      usageFeatureLabel(
                        uses.feature,
                        language: context.language,
                      ),
                    ),
                    subtitle: Text(
                      usageFeatureLine(uses, language: context.language),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Text(context.strings.usageIntro),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class const _Header(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
    child: Text(text, style: AppTheme.groupLabel(context)),
  );
}

class const _Figure(final String label, final int value)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    title: Text(label),
    trailing: Text('$value', style: Theme.of(context).textTheme.titleMedium),
  );
}

/// One bar per day, oldest on the left; read out as today's sessions and
/// the most in a day.
class const _DailyBars(final UsageReport report) extends StatelessWidget {
  static const _height = 64.0;

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    final most = report.daily.fold(
      1,
      (m, d) => d.accounts > m ? d.accounts : m,
    );
    final summary = usageDailySummary(report, language: context.language);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: summary,
            excludeSemantics: true,
            child: SizedBox(
              height: _height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in report.daily)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Container(
                          height: day.accounts == 0
                              ? 2
                              : _height * day.accounts / most,
                          color: day.accounts == 0
                              ? colours.outlineVariant
                              : colours.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(child: Text(summary)),
        ],
      ),
    );
  }
}
