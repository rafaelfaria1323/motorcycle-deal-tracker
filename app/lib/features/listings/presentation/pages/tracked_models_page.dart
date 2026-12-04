import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/widgets/collapsible_section.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../../core/widgets/state_message.dart';
import '../../../settings/domain/accounts_repository.dart';
import '../../domain/entities/catalog_model.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../colour_text.dart';
import '../../../favourites/presentation/cubit/favourites_cubit.dart';
import '../cubit/listings_cubit.dart';
import '../filter_sections_text.dart';
import '../model_picker_text.dart';
import '../tracked_models_text.dart';
import '../widgets/add_model_sheet.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_sheet.dart';

/// Lets the account choose which catalog models it follows, from which
/// year, and add new ones. The collector runs the searches of the models
/// any account follows.
class const TrackedModelsPage({super.key}) extends StatefulWidget {
  @override
  State<TrackedModelsPage> createState() => _TrackedModelsPageState();
}

class _TrackedModelsPageState extends State<TrackedModelsPage> {
  final _repository = getIt<CatalogRepository>();
  List<CatalogModel>? _models;
  bool _failed = false;

  /// Models with a change on its way, so a switch can't be flipped twice.
  final _saving = <String>{};

  /// Something was saved: Ofertas' models and listings change with it.
  bool _changed = false;

  /// Only admins type the new-bike list price (N.58: the fallback when
  /// too few new bikes are for sale at dealers).
  late final Future<bool> _admin = getIt<AccountsRepository>()
      .isAdmin()
      .catchError((Object _) => false);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_changed) {
      unawaited(getIt<ListingsCubit>().load(models: true));
      // The favourite-colour marks come with the listings.
      unawaited(getIt<FavouritesCubit>().load());
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final models = await _repository.getModels();
      if (mounted) setState(() => _models = models);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Shows [change] at once, saves it, and puts [model] back if that fails.
  Future<void> _save(
    CatalogModel model,
    CatalogModel change,
    Future<void> Function() save,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving.add(model.id);
      _replace(change);
    });
    try {
      await save();
      _changed = true;
      // Other accounts' models count in the searches: show what is stored.
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _replace(model));
      showMessage(messenger, _errorText(e));
      // Part of a change may have been saved: show what is stored.
      await _load();
    } finally {
      if (mounted) setState(() => _saving.remove(model.id));
    }
  }

  Future<void> _toggle(CatalogModel model, bool tracked) => _save(
    model,
    model.copyWith(isTracked: tracked),
    () => _repository.setTracked(model.id, tracked: tracked),
  );

  Future<void> _edit(CatalogModel model) async {
    final admin = await _admin;
    if (!mounted) return;
    final edited = await showAppSheet<_ModelEdit>(
      context: context,
      builder: (_) => _ModelDialog(
        model: model,
        canSetPrice: admin,
        // Shared by every account (N.154): its own while nobody else
        // follows it.
        canChangeModel: admin || !model.followedByOthers,
        // Never taken from the accounts that follow it, an admin's too.
        canRemove: !model.followedByOthers,
      ),
    );
    if (edited == null || !mounted) return;
    if (edited.remove) {
      await _remove(model);
      return;
    }
    final yearChanged =
        edited.year != model.minYear || edited.lastYear != model.maxYear;
    final priceChanged = edited.price != model.newPrice;
    final coloursChanged = !_sameColours(edited.colours, model.colours);
    final details = edited.details;
    if (!yearChanged && !priceChanged && !coloursChanged && details == null) {
      return;
    }

    await _save(
      model,
      model
          .copyWith(
            minYear: edited.year,
            maxYear: (edited.lastYear,),
            colours: edited.colours,
          )
          .withNewPrice(
            edited.price,
            priceChanged
                ? DateTime.now()
                : (model.newPriceCheckedAt ?? DateTime.now()),
          ),
      () async {
        if (yearChanged) {
          await _repository.setYears(
            model.id,
            minYear: edited.year,
            maxYear: edited.lastYear,
          );
        }
        if (priceChanged) {
          await _repository.setNewPrice(model.id, edited.price);
        }
        if (coloursChanged) {
          await _repository.setColours(model.id, edited.colours);
        }
        if (details != null) {
          await _repository.setDetails(
            model.id,
            engineCcMin: details.min,
            engineCcMax: details.max,
            aliases: details.aliases,
          );
        }
      },
    );
  }

  /// Asks, then takes [model] out of the catalog (N.154).
  Future<void> _remove(CatalogModel model) async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showAppSheet<bool>(
      context: context,
      builder: (context) => AppSheet(
        title: Text(
          strings.removeModelQuestion(brand: model.brand, model: model.model),
        ),
        content: Text(strings.removeModelExplanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.removeModel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving.add(model.id));
    try {
      await _repository.removeModel(model.id);
      _changed = true;
      showMessage(
        messenger,
        strings.modelRemoved(brand: model.brand, model: model.model),
      );
    } catch (e) {
      if (mounted) showMessage(messenger, _errorText(e));
    } finally {
      if (mounted) setState(() => _saving.remove(model.id));
    }
    if (mounted) await _load();
  }

  static bool _sameColours(List<String> a, List<String> b) =>
      a.toSet().containsAll(b) && b.toSet().containsAll(a);

  Future<void> _add() async {
    final messageStrings = context.strings;

    final messenger = ScaffoldMessenger.of(context);
    final added = await showAddModelSheet(context, _repository);
    if (added == null) return;
    try {
      await _repository.addModel(
        brand: added.brand,
        model: added.model,
        minYear: added.minYear,
        olxSearch: added.olxSearch,
        standvirtualSearch: added.standvirtualSearch,
        aliases: added.aliases,
        engineCcMin: added.engineCcMin,
        engineCcMax: added.engineCcMax,
      );
      _changed = true;
      showMessage(
        messenger,
        messageStrings.addedIncludedInNextCollection(
          brand: added.brand,
          model: added.model,
        ),
      );
      await _load();
    } catch (e) {
      showMessage(messenger, _errorText(e));
    }
  }

  String _errorText(Object e) => catalogSaveErrorText(
    e is PostgrestException ? e.code : null,
    language: context.language,
  );

  void _replace(CatalogModel model) {
    _models = [for (final m in _models!) m.id == model.id ? model : m];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const PageBackButton(),
        title: Text(context.strings.followedModels),
      ),
      floatingActionButton: _models == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(context.strings.addModel),
            ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_failed) {
      return StateMessage(
        icon: Icons.cloud_off_outlined,
        title: context.strings.couldNotLoadModels,
        actionLabel: context.strings.retry,
        onAction: _load,
      );
    }
    final models = _models;
    if (models == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(
            context.strings.chooseModelsYouWantToFollowAndEarliest,
            style: muted,
          ),
        ),
        // The rest of the explanation waits behind one line (N.183).
        CollapsibleSection(
          title: context.strings.trackedModelsHowItWorks,
          summary: context.strings.trackedModelsHowItWorksSummary,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Text(context.strings.trackedModelsHowItWorksBody, style: muted),
            const SizedBox(height: 12),
            Text(
              searchesLine(models, language: context.language),
              style: muted,
            ),
          ],
        ),
        for (final MapEntry(key: brand, value: brandModels) in modelsByBrand(
          models,
        ).entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(brand, style: theme.textTheme.titleMedium),
          ),
          for (final m in brandModels)
            ListTile(
              title: Text(m.model),
              // One line: years and new price; the sites are on the
              // model's sheet (N.183).
              subtitle: Text(modelSubtitle(m, language: context.language)),
              onTap: _saving.contains(m.id) ? null : () => _edit(m),
              trailing: Switch(
                value: m.isTracked,
                onChanged: _saving.contains(m.id)
                    ? null
                    : (tracked) => _toggle(m, tracked),
              ),
            ),
        ],
      ],
    );
  }
}

typedef _ModelEdit = ({
  int year,
  int? lastYear,
  double? price,
  List<String> colours,

  /// The corrected engine size range and other names; null: unchanged.
  ({int? min, int? max, List<String> aliases})? details,

  /// Remove the model instead (asked again before it is).
  bool remove,
});

/// Edits a model's first and last years, favourite colours and, for admins
/// ([canSetPrice]), new-bike price; with [canChangeModel] also its engine
/// size and other names, and with [canRemove] removes it (N.154). Returns
/// null if cancelled.
class const _ModelDialog({
  required final CatalogModel model,
  required final bool canSetPrice,
  required final bool canChangeModel,
  required final bool canRemove,
}) extends StatefulWidget {
  @override
  State<_ModelDialog> createState() => _ModelDialogState();
}

class _ModelDialogState extends State<_ModelDialog> {
  late int _year = widget.model.minYear;

  /// The last year (N.108); null: every year from [_year].
  late int? _lastYear = widget.model.maxYear;
  late final Set<String> _colours = {...widget.model.colours};
  late final _price = TextEditingController(
    text: widget.model.newPrice?.toStringAsFixed(0) ?? '',
  );
  late final _cc = TextEditingController(text: engineCcFieldText(widget.model));
  late final _aliases = TextEditingController(
    text: widget.model.aliases.join(', '),
  );
  final _maxYear = DateTime.now().year + 1;
  String? _priceError;
  String? _ccError;
  String? _aliasesError;

  @override
  void dispose() {
    _price.dispose();
    _cc.dispose();
    _aliases.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = widget.canSetPrice
        ? parseNewPrice(_price.text, language: context.language)
        : (price: widget.model.newPrice, error: null);
    final details = widget.canChangeModel
        ? modelDetailsEdit(
            widget.model,
            engineCc: _cc.text,
            aliases: _aliases.text,
            language: context.language,
          )
        : null;
    if (parsed.error != null ||
        details?.error != null ||
        details?.aliasesError != null) {
      setState(() {
        _priceError = parsed.error;
        _ccError = details?.error;
        _aliasesError = details?.aliasesError;
      });
      return;
    }
    Navigator.of(context).pop((
      year: _year,
      lastYear: _lastYear,
      price: parsed.price,
      // In the offered order, so equal choices compare equal.
      colours: [
        for (final code in colourLabels(language: context.language).keys)
          if (_colours.contains(code)) code,
      ],
      details: details != null && details.changed
          ? (min: details.min, max: details.max, aliases: details.aliases)
          : null,
      remove: false,
    ));
  }

  void _askRemove() => Navigator.of(context).pop((
    year: widget.model.minYear,
    lastYear: widget.model.maxYear,
    price: widget.model.newPrice,
    colours: widget.model.colours,
    details: null,
    remove: true,
  ));

  /// The model's own data, shared by every account (N.154).
  Widget _detailsSection(BuildContext context) {
    final cc = engineCcFieldText(widget.model);
    final summary = [
      if (cc.isNotEmpty) '$cc cc',
      ...widget.model.aliases,
    ].join(' · ');
    return CollapsibleSection(
      title: context.strings.modelDetails,
      summary: summary.isEmpty ? context.strings.any : summary,
      active: _ccError != null || _aliasesError != null,
      children: widget.canChangeModel
          ? [
              TextField(
                controller: _cc,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.strings.engineSizeOptional,
                  helperText:
                      context.strings.leaveBlankForAllEngineSizesForExample,
                  helperMaxLines: 3,
                  errorText: _ccError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _aliases,
                decoration: InputDecoration(
                  labelText: context.strings.otherNamesOptional,
                  helperText: context.strings.aliasesHelp,
                  helperMaxLines: 3,
                  errorText: _aliasesError,
                  errorMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(context.strings.modelDetailsHelp),
              const SizedBox(height: 8),
              if (widget.canRemove)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _askRemove,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.strings.removeModel),
                  ),
                )
              else
                Text(context.strings.modelFollowedByOthersAdmin),
            ]
          : [Text(context.strings.modelFollowedByOthers)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSheet(
      title: Text('${widget.model.brand} ${widget.model.model}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Where it is searched and its new-bike price, off the row
            // since N.183.
            Text(
              '${modelSites(widget.model, language: context.language)}\n'
              '${newPriceSubtitle(widget.model, language: context.language)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(context.strings.fromYear, style: theme.textTheme.titleSmall),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _year > 1990
                      ? () => setState(() => _year--)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('$_year', style: theme.textTheme.headlineSmall),
                IconButton(
                  onPressed: _year < _maxYear
                      ? () => setState(() {
                          _year++;
                          // The last year moves with the first.
                          if (_lastYear case final last? when last < _year) {
                            _lastYear = _year;
                          }
                        })
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Text(context.strings.firstYearHelp),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.strings.onlyUpToAYear),
              value: _lastYear != null,
              onChanged: (on) => setState(
                () => _lastYear = on
                    ? (DateTime.now().year < _year
                          ? _year
                          : DateTime.now().year)
                    : null,
              ),
            ),
            if (_lastYear case final last?) ...[
              Text(context.strings.upToYear, style: theme.textTheme.titleSmall),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: last > _year
                        ? () => setState(() => _lastYear = last - 1)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Text('$last', style: theme.textTheme.headlineSmall),
                  IconButton(
                    onPressed: last < _maxYear
                        ? () => setState(() => _lastYear = last + 1)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              Text(context.strings.lastYearHelp),
            ],
            const SizedBox(height: 16),
            CollapsibleSection(
              title: context.strings.preferredColours,
              summary: chosenSummary(
                [
                  for (final MapEntry(key: code, value: label) in colourLabels(
                    language: context.language,
                  ).entries)
                    if (_colours.contains(code)) label,
                ],
                none: context.strings.any,
                language: context.language,
              ),
              active: _colours.isNotEmpty,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final MapEntry(key: code, value: label)
                        in colourLabels(language: context.language).entries)
                      FilterChip(
                        label: Text(label),
                        selected: _colours.contains(code),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _colours.add(code)
                              : _colours.remove(code),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(context.strings.listingsInTheseColoursAreMarkedAndYou),
              ],
            ),
            const SizedBox(height: 16),
            _detailsSection(context),
            if (widget.canSetPrice) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: context.strings.newBikePriceInput,
                  helperText: context.strings.newPriceHelp,
                  helperMaxLines: 3,
                  errorText: _priceError,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.strings.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(context.strings.save)),
      ],
    );
  }
}
