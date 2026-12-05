import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/confirm_delete.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/show_message.dart';
import '../../domain/entities/owned_bike.dart';
import '../../domain/entities/ownership_settings.dart';
import '../../domain/repositories/ownership_settings_repository.dart';
import '../cubit/owned_bikes_cubit.dart';
import '../maintenance_guide_text.dart';
import '../maintenance_text.dart';
import '../owned_bike_text.dart';
import '../widgets/maintenance_bar.dart';
import '../widgets/owned_bike_lookup.dart';
import '../widgets/service_sheet.dart';

/// "Manutenção" (N.208), from a bike's card in A minha mota: every job's
/// bar, each with "Registar", and the jobs the owner logged, the latest
/// first. A job logged moves its bar to count from then; one logged with
/// the latest km also updates the odometer.
class const BikeServicesPage({required final String owned, super.key})
    extends StatefulWidget {
  @override
  State<BikeServicesPage> createState() => _BikeServicesPageState();
}

class _BikeServicesPageState extends State<BikeServicesPage> {
  final _cubit = getIt<OwnedBikesCubit>();

  // The owner's km a year, for the km today; the defaults when they
  // can't be read.
  late final Future<OwnershipSettings> _settings =
      getIt<OwnershipSettingsRepository>().get().catchError(
        (Object _) => const OwnershipSettings(),
      );

  @override
  void initState() {
    super.initState();
    // Opened straight on this page (the phone restoring it), the bikes
    // are not loaded yet.
    if (_cubit.state.status == .initial) unawaited(_cubit.load());
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(fallback: AppRoutes.myBike),
        title: Text(strings.maintenanceTitle),
      ),
      body: OwnedBikeLookup(
        cubit: _cubit,
        owned: widget.owned,
        builder: (context, bike) => FutureBuilder<OwnershipSettings>(
          future: _settings,
          builder: (context, snapshot) => switch (snapshot.data) {
            final settings? => _ServicesView(
              bike: bike,
              kmPerYear: settings.kmPerYear,
            ),
            null => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

class const _ServicesView({
  required final OwnedBike bike,
  required final int kmPerYear,
}) extends StatelessWidget {
  Future<void> _log(
    BuildContext context, {
    required int? km,
    MaintenanceKind? job,
  }) async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final done = await showServiceSheet(context, job: job, km: km);
    if (done == null) return;
    final saved = await getIt<OwnedBikesCubit>().logService(bike, done);
    showMessage(
      messenger,
      saved ? strings.maintenanceLogged : strings.couldNotSaveTryAgain,
    );
  }

  Future<void> _delete(BuildContext context, ServiceRecord record) async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDelete(
      context,
      title: strings.maintenanceDeleteQuestion,
      message: strings.maintenanceDeleteMessage(
        job: maintenanceKindName(record.done.job, language: context.language),
        day: Formatters.date(record.done.doneOn),
      ),
    );
    if (!confirmed) return;
    if (!await getIt<OwnedBikesCubit>().removeService(record.id)) {
      showMessage(messenger, strings.couldNotDeleteTryAgain);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: AppTheme.tabularFigures,
    );
    final today = DateTime.now();
    final km = mileageNow(
      bike.purchase,
      kmPerYear: kmPerYear,
      today: today,
      reading: bike.odometer,
    );
    final due = bikeMaintenance(bike, mileage: km, today: today);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(ownedBikeTitle(bike), style: theme.textTheme.titleMedium),
        if (km != null)
          Text(
            mileageNowText(
              km,
              read: mileageIsRead(bike.odometer, today),
              language: language,
            ),
            style: muted,
          ),
        const SizedBox(height: 16),
        SectionCard(
          title: strings.maintenanceUpcoming,
          children: [
            for (final d in due)
              MaintenanceBar(
                due: d,
                onLog: () => unawaited(_log(context, km: km, job: d.kind)),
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
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: strings.maintenanceHistory,
          children: [
            if (bike.services.isEmpty)
              Text(strings.maintenanceHistoryEmpty, style: muted)
            else
              for (final record in bike.services)
                _ServiceRow(
                  record: record,
                  onDelete: () => unawaited(_delete(context, record)),
                ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: () => unawaited(_log(context, km: km)),
                icon: const Icon(Icons.add),
                label: Text(strings.maintenanceLogJob),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A logged job: its name, the day and km, then the cost and workshop
/// and the note, those given; delete at the end.
class const _ServiceRow({
  required final ServiceRecord record,
  required final VoidCallback onDelete,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final language = context.language;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: AppTheme.tabularFigures,
    );
    final done = record.done;
    final extra = serviceExtraText(done, language: language);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  maintenanceKindName(done.job, language: language),
                  style: theme.textTheme.titleSmall,
                ),
                Text(serviceWhenText(done, language: language), style: muted),
                if (extra != null) Text(extra, style: muted),
                if (done.note case final note?) Text(note, style: muted),
              ],
            ),
          ),
          IconButton(
            tooltip: context.strings.delete,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
