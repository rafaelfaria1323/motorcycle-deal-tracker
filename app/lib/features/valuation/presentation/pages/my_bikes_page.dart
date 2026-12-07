import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/confirm_delete.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/page_intro.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../listings/domain/repositories/catalog_repository.dart';
import '../../../listings/presentation/recall_text.dart';
import '../../../listings/presentation/widgets/add_model_sheet.dart';
import '../../../listings/presentation/widgets/recalls_card.dart';
import '../../../market/domain/repositories/market_behaviour_repository.dart';
import '../../domain/entities/bike_value.dart';
import '../../domain/entities/owned_bike.dart';
import '../../domain/entities/ownership_settings.dart';
import '../../domain/repositories/ownership_settings_repository.dart';
import '../cubit/owned_bikes_cubit.dart';
import '../maintenance_guide_text.dart';
import '../maintenance_text.dart';
import '../owned_bike_text.dart';
import '../widgets/care_sheet_section.dart';
import '../widgets/handover_tile.dart';
import '../widgets/maintenance_bar.dart';
import '../widgets/odometer_sheet.dart';
import '../widgets/owned_bike_form.dart';

/// "A minha mota" (Mais, or "Comprei esta" on an ad; N.67): the account's
/// own bikes, each with its value today against what was paid and the
/// maintenance jobs that are most urgent (all on its maintenance page).
class const MyBikesPage({super.key}) extends StatefulWidget {
  @override
  State<MyBikesPage> createState() => _MyBikesPageState();
}

class _MyBikesPageState extends State<MyBikesPage> {
  final _cubit = getIt<OwnedBikesCubit>();
  final _signedIn = getIt<SessionCubit>().state.signedIn;

  // The owner's km a year (Mais' cost of ownership figures), shared by
  // every bike; the defaults when they can't be read.
  late final Future<OwnershipSettings> _settings =
      getIt<OwnershipSettingsRepository>().get().catchError(
        (Object _) => const OwnershipSettings(),
      );

  @override
  void initState() {
    super.initState();
    if (_signedIn) unawaited(_cubit.load());
  }

  Future<void> _add() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    // The whole catalog (N.170); any other through "Outra marca ou
    // modelo…" (N.120), so a list that can't be read still leaves that.
    final (models, eClutchFrom) = await (
      _catalogModels(),
      eClutchModels(),
    ).wait;
    if (!mounted) return;
    final bike = await showOwnedBikeForm(
      context,
      initial: null,
      models: models,
      pickOther: () => _pickOtherModel(context),
      eClutchFrom: eClutchFrom,
    );
    if (bike == null) return;
    if (!await _cubit.add(bike)) {
      showMessage(messenger, strings.couldNotSaveTryAgain);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const PageBackButton(),
      title: Text(context.strings.myBike),
    ),
    floatingActionButton: _signedIn
        ? FloatingActionButton.extended(
            onPressed: () => unawaited(_add()),
            icon: const Icon(Icons.add),
            label: Text(context.strings.myBikeAdd),
          )
        : null,
    body: !_signedIn
        ? StateMessage(
            icon: Icons.lock_outline,
            title: context.strings.availableWhenSignedIn,
            message: context.strings.myBikeSubtitle,
          )
        : BlocBuilder<OwnedBikesCubit, OwnedBikesState>(
            bloc: _cubit,
            builder: (context, state) => switch (state.status) {
              .failure => StateMessage(
                icon: Icons.cloud_off,
                title: context.strings.myBikeCouldNotLoad,
                actionLabel: context.strings.retry,
                onAction: () => unawaited(_cubit.load()),
              ),
              .initial || .loading when state.bikes.isEmpty => const Center(
                child: CircularProgressIndicator(),
              ),
              _ => ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  // The bar names the page (N.182).
                  PageIntro(description: context.strings.myBikeIntro),
                  const SizedBox(height: 16),
                  // Not a StateMessage: it scrolls itself, and can't sit
                  // in this list.
                  if (state.bikes.isEmpty)
                    SectionCard(
                      title: context.strings.myBikeNone,
                      children: [Text(context.strings.myBikeNoneHint)],
                    ),
                  for (final bike in state.bikes)
                    _OwnedBikeCard(
                      key: ValueKey(bike.id),
                      bike: bike,
                      settings: _settings,
                    ),
                  // Every guide (N.162), for no bike or for several; one
                  // bike's card already opens its own guides, with its
                  // videos and figures (N.167).
                  if (state.bikes.length != 1)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(Icons.build_outlined),
                        title: Text(context.strings.maintenanceGuides),
                        subtitle: Text(
                          context.strings.maintenanceGuidesSubtitle,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => unawaited(
                          context.push(AppRoutes.maintenanceGuides()),
                        ),
                      ),
                    ),
                ],
              ),
            },
          ),
  );
}

class const _OwnedBikeCard({
  required final OwnedBike bike,
  required final Future<OwnershipSettings> settings,
  super.key,
}) extends StatefulWidget {
  @override
  State<_OwnedBikeCard> createState() => _OwnedBikeCardState();
}

class _OwnedBikeCardState extends State<_OwnedBikeCard> {
  late Future<_BikeNow> _now = _load();

  @override
  void didUpdateWidget(_OwnedBikeCard old) {
    super.didUpdateWidget(old);
    if (old.bike != widget.bike) _now = _load();
  }

  /// The odometer today (by the latest reading, N.206), then the value
  /// at it (null when it can't be read).
  Future<_BikeNow> _load() async {
    final purchase = widget.bike.purchase;
    final settings = await widget.settings;
    final today = DateTime.now();
    final km = mileageNow(
      purchase,
      kmPerYear: settings.kmPerYear,
      today: today,
      reading: widget.bike.odometer,
    );
    final value = await getIt<MarketBehaviourRepository>()
        .getBikeValue(
          purchase.motorcycleId,
          year: purchase.year,
          mileage: km,
          eClutch: purchase.eClutch,
        )
        .then<BikeValue?>((v) => v, onError: (Object _) => null);
    return (km: km, kmPerYear: settings.kmPerYear, today: today, value: value);
  }

  /// "Atualizar km" (N.206): today's reading, kept; the card follows it.
  Future<void> _updateOdometer() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final bike = widget.bike;
    final km = await showOdometerSheet(
      context,
      atPurchase: bike.purchase.mileageAtPurchase,
    );
    if (km == null) return;
    if (!await getIt<OwnedBikesCubit>().setOdometer(
      bike.id,
      km,
      DateTime.now(),
    )) {
      showMessage(messenger, strings.couldNotSaveTryAgain);
    }
  }

  Future<void> _edit() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final bike = widget.bike;
    // The model can be changed too (N.170): a bike added as another name
    // ("CB 650") moves to the catalog's own (the CB650R).
    final (models, eClutchFrom) = await (
      _catalogModels(
        current: (id: bike.purchase.motorcycleId, name: bike.name),
      ),
      eClutchModels(),
    ).wait;
    if (!mounted) return;
    final edited = await showOwnedBikeForm(
      context,
      title: ownedBikeTitle(bike),
      initial: bike.purchase,
      models: models,
      pickOther: () => _pickOtherModel(context),
      listingId: bike.purchase.listingId,
      eClutchFrom: {
        ...eClutchFrom,
        bike.purchase.motorcycleId: ?bike.eClutchFrom,
      },
    );
    if (edited == null) return;
    if (!await getIt<OwnedBikesCubit>().edit(bike.id, edited)) {
      showMessage(messenger, strings.couldNotSaveTryAgain);
    }
  }

  Future<void> _delete() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDelete(
      context,
      title: strings.myBikeDeleteTitle,
      message: strings.myBikeDeleteMessage(name: widget.bike.name),
    );
    if (!confirmed) return;
    if (!await getIt<OwnedBikesCubit>().remove(widget.bike.id)) {
      showMessage(messenger, strings.couldNotDeleteTryAgain);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bike = widget.bike;
    final language = context.language;
    // The EU recalls that can cover its year (N.87).
    final recalls = recallLines(
      bike.recalls,
      applying: true,
      language: language,
    );
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        title: ownedBikeTitle(bike),
        action: PopupMenuButton<bool>(
          tooltip: context.strings.options,
          onSelected: (edit) => unawaited(edit ? _edit() : _delete()),
          itemBuilder: (context) => [
            PopupMenuItem(value: true, child: Text(context.strings.edit)),
            PopupMenuItem(value: false, child: Text(context.strings.delete)),
          ],
        ),
        footnote: context.strings.myBikeFootnote,
        children: [
          Text(purchaseText(bike.purchase, language: language), style: muted),
          // The days after the purchase (N.213): first, as the one thing
          // with a deadline.
          HandoverTile(bike: bike, today: DateTime.now()),
          const SizedBox(height: 12),
          FutureBuilder<_BikeNow>(
            future: _now,
            builder: (context, snapshot) {
              final data = snapshot.data;
              if (data == null) {
                return const LinearProgressIndicator();
              }
              final (:km, :kmPerYear, :today, :value) = data;
              final change = value == null
                  ? null
                  : valueChange(value, bike.purchase.pricePaid);
              final due = bikeMaintenance(bike, mileage: km, today: today);
              final more = due.length - cardMaintenanceShown;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (km != null)
                    Text(
                      mileageNowText(
                        km,
                        read: mileageIsRead(bike.odometer, today),
                        language: language,
                      ),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  // What the km come from, and today's reading (N.206).
                  Text(
                    mileageSourceText(
                      bike.purchase,
                      kmPerYear: kmPerYear,
                      today: today,
                      reading: bike.odometer,
                      language: language,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 0,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () => unawaited(_updateOdometer()),
                    icon: const Icon(Icons.speed_outlined),
                    label: Text(context.strings.myBikeOdometerAction),
                  ),
                  if (value != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      valueTodayText(value, language: language),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                  if (change != null)
                    Text(valueChangeText(change, language: language)),
                  if (bike.values.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      context.strings.myBikeValueByMonth,
                      style: AppTheme.groupLabel(context),
                    ),
                    for (final line in monthlyValueLines(
                      bike.values,
                      language: language,
                    ))
                      Text(line, style: muted),
                  ],
                  // The two most urgent jobs (N.177, N.208); all of them,
                  // with the log, on the maintenance page.
                  for (final d in due.take(cardMaintenanceShown))
                    MaintenanceBar(
                      due: d,
                      onHowTo: () => unawaited(
                        context.push(
                          AppRoutes.maintenanceGuide(
                            guideFor(d.kind).name,
                            bike: bike.name,
                            owned: bike.id,
                          ),
                        ),
                      ),
                    ),
                  if (more > 0)
                    Text(
                      context.strings.maintenanceMore(count: more),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // The jobs' bars and the service log (N.208).
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(context.push(AppRoutes.bikeServices(bike.id))),
                icon: const Icon(Icons.event_note_outlined),
                label: Text(context.strings.maintenanceOpen),
              ),
              OutlinedButton.icon(
                onPressed: () => unawaited(
                  context.push(
                    AppRoutes.maintenanceGuides(
                      bike: bike.name,
                      owned: bike.id,
                    ),
                  ),
                ),
                icon: const Icon(Icons.build_outlined),
                label: Text(context.strings.maintenanceGuides),
              ),
              // The sale, step by step (N.198).
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(context.push(AppRoutes.sellBike(bike.id))),
                icon: const Icon(Icons.sell_outlined),
                label: Text(context.strings.sellAction),
              ),
            ],
          ),
          // The figures from its owner's manual (N.163).
          CareSheetSection(sheet: bike.careSheet),
          if (recalls.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              context.strings.recallsTitle,
              style: AppTheme.groupLabel(context),
            ),
            for (final line in recalls) RecallTile(line: line),
            Text(context.strings.recallsNote, style: muted),
          ],
        ],
      ),
    );
  }
}

/// A bike's card figures: its km today ([mileageNow]), the km a year
/// they go on at without the owner's own pace, the day they are for, and
/// its value at them.
typedef _BikeNow = ({int? km, int kmPerYear, DateTime today, BikeValue? value});

/// The models a bike can be: the whole catalog (N.170), with [current]
/// kept when it can't be read.
Future<List<OwnedBikeModel>> _catalogModels({OwnedBikeModel? current}) =>
    getIt<CatalogRepository>()
        .getModels()
        .catchError((Object _) => const <Never>[])
        .then((catalog) => ownedBikeModels(catalog, current: current));

/// "Outra marca ou modelo…": the sites' brands and models, then the
/// catalog's model for it, added when new (followed by nobody; owning
/// the bike keeps it collected).
Future<OwnedBikeModel?> _pickOtherModel(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = context.strings.bikeValueCouldNotUseModel;
  final picked = await showAddModelSheet(
    context,
    getIt<CatalogRepository>(),
    forValue: true,
  );
  if (picked == null) return null;
  try {
    final id = await getIt<MarketBehaviourRepository>().bikeValueModel(
      brand: picked.brand,
      model: picked.model,
      olxSearch: picked.olxSearch,
      standvirtualSearch: picked.standvirtualSearch,
      engineCcMin: picked.engineCcMin,
      engineCcMax: picked.engineCcMax,
    );
    return (id: id, name: '${picked.brand} ${picked.model}');
  } on Object {
    showMessage(messenger, failed);
    return null;
  }
}
