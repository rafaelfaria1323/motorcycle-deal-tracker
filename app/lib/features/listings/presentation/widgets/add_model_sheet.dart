import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/entities/site_model.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../model_picker_text.dart';
import '../tracked_models_text.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/searchable_picker.dart';

/// What the "add a model" form returns.
typedef NewModel = ({
  String brand,
  String model,
  int minYear,
  String? olxSearch,
  String? standvirtualSearch,
  List<String> aliases,
  int? engineCcMin,
  int? engineCcMax,
});

/// Asks for a model to track on both sites; returns null if cancelled.
/// Known site filters are kept; the database builds any missing searches.
/// [forValue]: the model of a bike to value ("Quanto vale a minha mota"),
/// without the first year and other names (its minYear is unused).
Future<NewModel?> showAddModelSheet(
  BuildContext context,
  CatalogRepository repository, {
  bool forValue = false,
}) {
  return showModalBottomSheet<NewModel>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _AddModelSheet(repository, forValue: forValue),
  );
}

class const _AddModelSheet(
  final CatalogRepository repository, {
  required final bool forValue,
}) extends StatefulWidget {
  @override
  State<_AddModelSheet> createState() => _AddModelSheetState();
}

class _AddModelSheetState extends State<_AddModelSheet> {
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _cc = TextEditingController();
  final _year = TextEditingController(text: '${DateTime.now().year - 3}');
  final _aliases = TextEditingController();

  /// The picked model's name, editable (N.171): a site's model can be a
  /// family ("CB"), and the person names their own version ("CB650R").
  final _name = TextEditingController();

  /// The name was typed, so a new pick or engine size no longer rewrites it.
  bool _nameEdited = false;
  Map<String, String> _problems = const {};

  List<SiteMake>? _makes;
  String? _makesProblem;
  String? _modelsProblem;
  bool _byHand = false;
  SiteMake? _make;
  List<SiteModel> _makeModels = const [];
  bool _loadingModels = false;
  SiteModel? _picked;

  @override
  void initState() {
    super.initState();
    _loadMakes();
    _cc.addListener(() => setState(_syncName));
  }

  @override
  void dispose() {
    for (final c in [_brand, _model, _cc, _year, _aliases, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadMakes() async {
    try {
      final makes = sortedMakes(await widget.repository.getSiteMakes());
      if (mounted) setState(() => _makes = makes);
    } catch (_) {
      if (mounted) {
        setState(() {
          _makes = const [];
          _makesProblem = context.strings.couldNotLoadMakesYouCanEnterMake;
        });
      }
    }
  }

  Future<void> _pickMake(SiteMake make) async {
    setState(() {
      _make = make;
      _picked = null;
      _nameEdited = false;
      _syncName();
      _makeModels = const [];
      _loadingModels = true;
      _modelsProblem = null;
    });
    try {
      final models = await widget.repository.getSiteModels(make.id);
      if (mounted && _make == make) {
        setState(() {
          _makeModels = models;
          _loadingModels = false;
        });
      }
    } catch (_) {
      if (mounted && _make == make) {
        setState(() {
          _modelsProblem = context.strings.couldNotLoadModelsYouCanEnterModel;
          _loadingModels = false;
        });
      }
    }
  }

  /// The engine size typed, null when empty or invalid.
  int? get _engineCc => parseEngineCc(_cc.text, language: context.language).cc;

  /// The name field follows the pick and the engine size until typed in.
  void _syncName() {
    if (_nameEdited) return;
    final picked = _picked;
    _name.text = picked == null ? '' : pickedModelName(picked.name, _engineCc);
  }

  /// What the picker gives: the name (as typed, N.171) and the searches.
  ({String brand, String model, String standvirtual, String? olx})?
  get _fromPicker {
    final make = _make;
    final picked = _picked;
    if (make == null || picked == null) return null;
    final olx = olxModelFor(_makeModels, picked);
    return (
      brand: make.name,
      model: switch (_name.text.trim()) {
        '' => pickedModelName(picked.name, _engineCc),
        final typed => typed,
      },
      standvirtual: standvirtualSearchFor(make.id, picked.id, _engineCc),
      olx: olx == null ? null : olxSearchFor(olx.makeId, olx.id),
    );
  }

  bool get _usePicker => !_byHand && (_makes?.isNotEmpty ?? false);

  /// Switches to typing, starting from what was picked.
  void _typeByHand() {
    final picked = _fromPicker;
    setState(() {
      _byHand = true;
      _brand.text = _make?.name ?? _brand.text;
      if (picked != null) {
        _model.text = picked.model;
      }
    });
  }

  void _submit() {
    final picked = _usePicker ? _fromPicker : null;
    final engine = parseEngineCc(_cc.text, language: context.language);
    final problems = {
      ...newModelProblems(
        brand: _usePicker ? (_make?.name ?? '') : _brand.text,
        model: _usePicker ? (picked?.model ?? '') : _model.text,
        year: _year.text,
        language: context.language,
      ),
      'cc': ?engine.error,
    };
    if (_usePicker) {
      if (_make == null) problems['brand'] = context.strings.chooseMake;
      if (picked == null) problems['model'] = context.strings.chooseModel;
    }
    if (problems.isNotEmpty) {
      setState(() => _problems = problems);
      return;
    }
    final range = engine.cc == null ? null : engineRange(engine.cc!);
    Navigator.of(context).pop((
      brand: picked?.brand ?? _brand.text.trim(),
      model: picked?.model ?? pickedModelName(_model.text, engine.cc),
      minYear: int.parse(_year.text.trim()),
      olxSearch: picked?.olx,
      standvirtualSearch: picked?.standvirtual,
      aliases: parseAliases(_aliases.text),
      engineCcMin: range?.min,
      engineCcMax: range?.max,
    ));
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? problemKey,
    String? helper,
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 3,
          errorText: problemKey == null ? null : _problems[problemKey],
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  List<Widget> _pickerFields() {
    final makes = _makes!;
    final models = pickerModels(_makeModels);
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SearchablePickerField<SiteMake>(
          label: context.strings.make,
          searchHint: context.strings.searchMake,
          items: makes,
          itemLabel: (m) => m.name,
          selected: _make,
          errorText: _problems['brand'],
          onSelected: (m) {
            if (m != _make) unawaited(_pickMake(m));
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SearchablePickerField<SiteModel>(
          label: _loadingModels
              ? context.strings.loadingModels
              : context.strings.model,
          searchHint: context.strings.searchModel,
          enabled: _make != null && models.isNotEmpty,
          items: models,
          itemLabel: (m) => m.name,
          selected: _picked,
          errorText: _problems['model'],
          onSelected: (m) => setState(() {
            _picked = m;
            _syncName();
          }),
        ),
      ),
    ];
  }

  List<Widget> _typedFields() => [
    _field(_brand, context.strings.make, problemKey: 'brand'),
    _field(_model, context.strings.model, problemKey: 'model'),
  ];

  @override
  Widget build(BuildContext context) {
    final loading = _makes == null && !_byHand;
    final picked = _usePicker ? _fromPicker : null;
    final problem = _makesProblem ?? (_usePicker ? _modelsProblem : null);
    final forValue = widget.forValue;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              forValue
                  ? context.strings.bikeValueOtherModelTitle
                  : context.strings.addModel,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              forValue
                  ? context.strings.bikeValueOtherModelIntro
                  : context.strings.chooseMakeAndModelWeSearchOLXAnd,
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    problem,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ...(_usePicker ? _pickerFields() : _typedFields()),
              _field(
                _cc,
                context.strings.engineSizeOptional,
                problemKey: 'cc',
                keyboard: TextInputType.number,
                helper: context.strings.leaveBlankForAllEngineSizesForExample,
              ),
              if (_usePicker && _picked != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _name,
                    onChanged: (_) => setState(() => _nameEdited = true),
                    decoration: InputDecoration(
                      labelText: context.strings.pickedModelNameLabel,
                      helperText: context.strings.pickedModelNameHelp,
                      helperMaxLines: 4,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              if (picked != null && !forValue)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    context.strings.following(
                      brand: picked.brand,
                      model: picked.model,
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (!forValue) ...[
                _field(
                  _year,
                  context.strings.fromYear,
                  problemKey: 'year',
                  keyboard: TextInputType.number,
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 8),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(context.strings.otherModelNames),
                  children: [
                    _field(
                      _aliases,
                      context.strings.otherNamesOptional,
                      helper: context.strings.aliasesHelp,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _submit,
                child: Text(
                  forValue
                      ? context.strings.bikeValueOtherModelUse
                      : context.strings.add,
                ),
              ),
            ],
            if (_usePicker || loading)
              TextButton(
                onPressed: _typeByHand,
                child: Text(context.strings.enterManually),
              ),
          ],
        ),
      ),
    );
  }
}
