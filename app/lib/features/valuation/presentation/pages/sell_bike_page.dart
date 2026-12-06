import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../listings/domain/entities/listing_sort.dart';
import '../../../listings/presentation/cubit/listings_cubit.dart';
import '../../../market/domain/entities/exit_price.dart';
import '../../../market/domain/entities/market_behaviour.dart';
import '../../../market/domain/repositories/market_behaviour_repository.dart';
import '../../domain/entities/bike_value.dart';
import '../../domain/entities/owned_bike.dart';
import '../../domain/entities/ownership_settings.dart';
import '../../domain/entities/sale_month.dart';
import '../../domain/repositories/ownership_settings_repository.dart';
import '../../domain/repositories/sale_months_repository.dart';
import '../bike_value_text.dart';
import '../cubit/owned_bikes_cubit.dart';
import '../owned_bike_text.dart';
import '../sale_text.dart';
import '../widgets/owned_bike_lookup.dart';

/// What the sale page reads for one bike; each part null when it could
/// not be read, so the rest still shows.
typedef _SaleData = ({
  int? mileage,
  BikeValue? value,
  MarketBehaviour? market,
  ExitPrice? exit,
  List<SaleMonth>? months,
});

/// "Vender a minha mota" (N.198), from a bike's card in A minha mota: the
/// price to ask and the least to accept, the best month to advertise, the
/// photos and papers to have ready, the ad's text to paste and what the
/// bike's value buys with a little more.
class const SellBikePage({required final String owned, super.key})
    extends StatefulWidget {
  @override
  State<SellBikePage> createState() => _SellBikePageState();
}

class _SellBikePageState extends State<SellBikePage> {
  final _cubit = getIt<OwnedBikesCubit>();
  Future<_SaleData>? _data;
  OwnedBike? _loadedFor;

  @override
  void initState() {
    super.initState();
    // Opened straight on this page (the phone restoring it), the bikes
    // are not loaded yet.
    if (_cubit.state.status == .initial) unawaited(_cubit.load());
  }

  Future<_SaleData> _load(OwnedBike bike) async {
    final purchase = bike.purchase;
    final settings = await getIt<OwnershipSettingsRepository>()
        .get()
        .catchError((Object _) => const OwnershipSettings());
    final km = mileageNow(
      purchase,
      kmPerYear: settings.kmPerYear,
      today: DateTime.now(),
      reading: bike.odometer,
    );
    final market = getIt<MarketBehaviourRepository>();
    Future<T?> orNull<T>(Future<T> future) =>
        future.then<T?>((v) => v, onError: (Object _) => null);
    final (value, behaviour, exit, months) = await (
      orNull(
        market.getBikeValue(
          purchase.motorcycleId,
          year: purchase.year,
          mileage: km,
          eClutch: purchase.eClutch,
        ),
      ),
      orNull(market.getForModel(purchase.motorcycleId)),
      orNull(
        market.getExitPrice(
          purchase.motorcycleId,
          year: purchase.year,
          mileage: km,
        ),
      ),
      orNull(getIt<SaleMonthsRepository>().months()),
    ).wait;
    return (
      mileage: km,
      value: value,
      market: behaviour,
      exit: exit,
      months: months,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(strings.sellTitle),
      ),
      body: OwnedBikeLookup(
        cubit: _cubit,
        owned: widget.owned,
        builder: (context, bike) {
          if (_loadedFor != bike) {
            _loadedFor = bike;
            _data = _load(bike);
          }
          return FutureBuilder<_SaleData>(
            future: _data,
            builder: (context, snapshot) {
              final data = snapshot.data;
              if (data == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return _SaleView(bike: bike, data: data);
            },
          );
        },
      ),
    );
  }
}

class const _SaleView({
  required final OwnedBike bike,
  required final _SaleData data,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final value = data.value;
    final prices = value == null ? null : salePrices(value, data.market);
    final months = data.months;
    final jobs = saleJobsDue(
      bike,
      mileage: data.mileage,
      today: DateTime.now(),
    );
    final history = saleHistoryText(bike);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(ownedBikeTitle(bike), style: theme.textTheme.titleMedium),
        Text(
          askedBikeLine(
            bike.name,
            bike.purchase.year,
            data.mileage,
            language: language,
          ),
          style: muted,
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: strings.sellPriceTitle,
          footnote: strings.bikeValueNote,
          children: [
            if (value == null)
              Text(strings.bikeValueCouldNotCalculate)
            else ...[
              for (final line in bikeValueLines(
                value,
                data.market,
                exit: data.exit,
                language: language,
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    line.text,
                    style: line.kind == .estimate
                        ? theme.textTheme.titleSmall
                        : null,
                  ),
                ),
              if (prices != null)
                Text(
                  saleFloorLine(prices, language: language),
                  style: theme.textTheme.titleSmall,
                ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        // The jobs a buyer would take off the price, beside the price
        // (N.210).
        if (jobs.isNotEmpty) ...[
          SectionCard(
            title: strings.sellBeforeTitle,
            children: [
              Text(strings.sellBeforeIntro, style: muted),
              const SizedBox(height: 8),
              for (final due in jobs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(saleJobLine(due, language: language)),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (months != null) ...[
          SectionCard(
            title: strings.sellWhenTitle,
            children: [
              for (final line in saleMonthLines(
                months,
                DateTime.now(),
                language: language,
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(line),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _Checklist(
          title: strings.sellPhotosTitle,
          items: salePhotoChecklist(language: language),
        ),
        const SizedBox(height: 12),
        _Checklist(
          title: strings.sellDocumentsTitle,
          items: saleDocumentChecklist(language: language),
        ),
        const SizedBox(height: 12),
        _CopyText(
          title: strings.sellAdTitle,
          note: strings.sellAdNote,
          copyLabel: strings.sellAdCopy,
          copied: strings.sellAdCopied,
          text: saleAdText(bike, mileage: data.mileage, asking: prices?.asking),
        ),
        if (history != null) ...[
          const SizedBox(height: 12),
          _CopyText(
            title: strings.sellHistoryTitle,
            note: strings.sellHistoryNote,
            copyLabel: strings.sellHistoryCopy,
            copied: strings.sellHistoryCopied,
            text: history,
          ),
        ],
        if (prices != null) ...[
          const SizedBox(height: 12),
          _Upgrade(bike: bike, value: prices.value),
        ],
      ],
    );
  }
}

/// A list to tick off while getting ready; the ticks are not kept.
class const _Checklist({
  required final String title,
  required final List<String> items,
}) extends StatefulWidget {
  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  final _done = <int>{};

  @override
  Widget build(BuildContext context) => SectionCard(
    title: widget.title,
    children: [
      for (final (i, item) in widget.items.indexed)
        CheckboxListTile(
          value: _done.contains(i),
          onChanged: (checked) => setState(() {
            if (checked ?? false) {
              _done.add(i);
            } else {
              _done.remove(i);
            }
          }),
          title: Text(item),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
    ],
  );
}

/// A text to copy: the ad, or the service history for a buyer (N.210).
class const _CopyText({
  required final String title,
  required final String note,
  required final String copyLabel,
  required final String copied,
  required final String text,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: title,
      footnote: note,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(text),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: text));
              showMessage(messenger, copied);
            },
            icon: const Icon(Icons.copy_outlined),
            label: Text(copyLabel),
          ),
        ),
      ],
    );
  }
}

/// "Trocar por outra": what the bike's value buys with a little more, as
/// Ofertas filtered to it, the best deals first.
class const _Upgrade({
  required final OwnedBike bike,
  required final double value,
}) extends StatefulWidget {
  @override
  State<_Upgrade> createState() => _UpgradeState();
}

class _UpgradeState extends State<_Upgrade> {
  int _extra = upgradeExtras[1];

  Future<void> _open() async {
    final listings = getIt<ListingsCubit>();
    if (listings.state.status == .initial) await listings.load();
    unawaited(
      listings.applyFilters(
        upgradeFilters(widget.bike, widget.value, _extra),
        sort: ListingSort.dealScoreDesc,
      ),
    );
    if (mounted) context.go(AppRoutes.deals);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    return SectionCard(
      title: strings.sellUpgradeTitle,
      children: [
        Text(strings.sellUpgradeIntro),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final extra in upgradeExtras)
              ChoiceChip(
                label: Text(signedPrice(extra.toDouble(), language: language)),
                selected: extra == _extra,
                onSelected: (_) => setState(() => _extra = extra),
              ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => unawaited(_open()),
          icon: const Icon(Icons.search),
          label: Text(
            upgradeButtonText(
              widget.bike,
              widget.value,
              _extra,
              language: language,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          strings.sellUpgradeNote,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
