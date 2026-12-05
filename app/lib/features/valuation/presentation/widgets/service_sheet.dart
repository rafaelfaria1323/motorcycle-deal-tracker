import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../maintenance_text.dart';

/// "Registar manutenção" (N.208): a job done on the bike, with its day
/// (today unless changed), the km that day ([km], today's, to start
/// with) and, if the owner wants, the cost, the workshop and a note. A
/// day before the purchase is fine: the service book's jobs count too.
/// [job] comes chosen when opened from its bar. Gives the job, or null
/// when cancelled.
Future<ServiceDraft?> showServiceSheet(
  BuildContext context, {
  MaintenanceKind? job,
  int? km,
}) => showAppSheet<ServiceDraft>(
  context: context,
  builder: (_) => _ServiceSheet(job: job, km: km),
);

class const _ServiceSheet({
  required final MaintenanceKind? job,
  required final int? km,
}) extends StatefulWidget {
  @override
  State<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends State<_ServiceSheet> {
  final _today = DateTime.now();
  late MaintenanceKind _job = widget.job ?? .service;
  late DateTime _doneOn = _today;
  late final _km = TextEditingController(
    text: widget.km == null ? '' : '${widget.km}',
  );
  final _cost = TextEditingController();
  final _workshop = TextEditingController();
  final _note = TextEditingController();
  var _invalid = false;

  @override
  void dispose() {
    _km.dispose();
    _cost.dispose();
    _workshop.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _doneOn,
      firstDate: DateTime(1990),
      lastDate: _today,
      helpText: context.strings.maintenanceDoneOnLabel,
    );
    if (day != null && mounted) setState(() => _doneOn = day);
  }

  void _save() {
    final done = parseService(
      job: _job,
      doneOn: _doneOn,
      km: _km.text,
      cost: _cost.text,
      workshop: _workshop.text,
      note: _note.text,
    );
    if (done == null) {
      setState(() => _invalid = true);
    } else {
      Navigator.of(context).pop(done);
    }
  }

  TextField _field(
    TextEditingController controller,
    String label, {
    String? suffix,
    bool number = false,
    int maxLength = 80,
    int maxLines = 1,
  }) => TextField(
    controller: controller,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    maxLength: number ? null : maxLength,
    maxLines: maxLines,
    minLines: 1,
    style: number
        ? const TextStyle(fontFeatures: AppTheme.tabularFigures)
        : null,
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      border: const OutlineInputBorder(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final language = context.language;
    return AppSheet(
      title: Text(strings.maintenanceLogJob),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.maintenanceJobLabel,
                style: AppTheme.groupLabel(context),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in MaintenanceKind.values)
                    ChoiceChip(
                      label: Text(
                        maintenanceKindName(kind, language: language),
                      ),
                      selected: kind == _job,
                      onSelected: (_) => setState(() => _job = kind),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(strings.maintenanceDoneOnLabel),
                subtitle: Text(Formatters.date(_doneOn)),
                onTap: () => unawaited(_pickDate()),
              ),
              const SizedBox(height: 8),
              _field(
                _km,
                strings.maintenanceKmLabel,
                suffix: 'km',
                number: true,
              ),
              const SizedBox(height: 12),
              _field(
                _cost,
                strings.maintenanceCostLabel,
                suffix: '€',
                number: true,
              ),
              const SizedBox(height: 12),
              _field(_workshop, strings.maintenanceWorkshopLabel),
              const SizedBox(height: 4),
              _field(
                _note,
                strings.maintenanceNoteLabel,
                maxLength: 500,
                maxLines: 4,
              ),
              if (_invalid)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    strings.maintenanceInvalid,
                    style: AppTheme.errorText(context),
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
