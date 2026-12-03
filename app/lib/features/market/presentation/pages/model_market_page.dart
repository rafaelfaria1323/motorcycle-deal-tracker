import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../domain/entities/model_market.dart';
import '../../domain/repositories/market_behaviour_repository.dart';
import '../market_behaviour_text.dart';
import '../model_market_text.dart';
import '../../../listings/presentation/recall_text.dart';
import '../../../listings/presentation/widgets/icon_line.dart';
import '../../../listings/presentation/widgets/recalls_card.dart';
import '../../../listings/presentation/widgets/tracked_models_builder.dart';
import '../widgets/model_comparison_card.dart';
import '../widgets/price_trend_sparkline.dart';
import '../../../../core/localization/localizations.dart';

/// The tracked models side by side: asking prices, how fast listings leave
/// the market, price drops and depreciation. Cheapest typical price first.
class const ModelMarketPage({super.key}) extends StatefulWidget {
  @override
  State<ModelMarketPage> createState() => _ModelMarketPageState();
}

class _ModelMarketPageState extends State<ModelMarketPage> {
  late Future<List<ModelMarket>> _future = _load();

  Future<List<ModelMarket>> _load() async => byMedianPrice(
    await getIt<MarketBehaviourRepository>().getTrackedModels(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(context.strings.marketByModel),
      ),
      body: TrackedModelsBuilder(
        future: _future,
        onRetry: () => setState(() => _future = _load()),
        builder: (context, models) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (models.length >= 2) ModelComparisonCard(models: models),
              // What the prices are, once, before the cards (N.187).
              _PageNote(text: context.strings.marketPricesNote),
              for (final model in models) _ModelCard(model: model),
              // Where the recalls come from, once for every card (N.187).
              if (models.any((model) => model.recalls.isNotEmpty))
                _PageNote(text: context.strings.modelRecallsNote),
            ],
          );
        },
      ),
    );
  }
}

class const _ModelCard({required final ModelMarket model})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final behaviour = model.behaviour;
    final trend = trendWeeksWithData(model.trend);
    // Every year's (N.87): none is about one bike here.
    final recalls = [
      for (final recall in model.recalls)
        recallLine(recall, language: context.language),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(model.name, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            _PriceHeadline(model: model, trend: trend),
            for (final line in priceSpreadLines(
              model.prices,
              language: context.language,
            ))
              IconLine(icon: Icons.euro, text: line),
            IconLine(
              icon: Icons.show_chart,
              text: priceTrendLine(model.trend, language: context.language),
            ),
            if (behaviour != null)
              for (final line in marketLines(
                behaviour,
                language: context.language,
              ))
                IconLine(icon: Icons.insights_outlined, text: line),
            if (recalls.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                context.strings.modelRecallsTitle,
                style: AppTheme.groupLabel(context),
              ),
              for (final line in recalls)
                RecallTile(line: line, warning: false),
            ],
          ],
        ),
      ),
    );
  }
}

/// The figure a market card leads with (N.185): the median asking price,
/// large, the middle half and the range under it, and the weekly trend
/// beside it (under it on a narrow screen or with large text).
class const _PriceHeadline({
  required final ModelMarket model,
  required final List<PriceTrendWeek> trend,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headline = priceHeadline(model.prices, language: context.language);
    final sparkline = trend.length >= 2
        ? PriceTrendSparkline(weeks: trend)
        : null;
    if (headline == null) {
      return sparkline == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: sparkline,
            );
    }
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.strings.typicalAskingPriceLabel,
          style: AppTheme.groupLabel(context),
        ),
        // One unbreakable figure: shrunk rather than split on a tight row.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            headline.median,
            maxLines: 1,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ),
        Text(
          headline.spread,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final beside =
              sparkline != null &&
              constraints.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3;
          if (beside) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: figures),
                const SizedBox(width: 12),
                SizedBox(width: 120, child: sparkline),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              figures,
              if (sparkline != null) ...[const SizedBox(height: 8), sparkline],
            ],
          );
        },
      ),
    );
  }
}

/// A muted line of the page about every card.
class const _PageNote({required final String text}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
