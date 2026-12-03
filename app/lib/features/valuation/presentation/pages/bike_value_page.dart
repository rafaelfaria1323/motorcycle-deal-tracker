import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/formatting/formatters.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/page_intro.dart';
import '../../../../core/widgets/show_message.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/domain/repositories/catalog_repository.dart';
import '../../../listings/presentation/widgets/add_model_sheet.dart';
import '../../../listings/presentation/widgets/tracked_models_builder.dart';
import '../../../market/domain/entities/model_market.dart';
import '../../../market/domain/repositories/market_behaviour_repository.dart';
import '../../domain/entities/bike_condition.dart';
import '../../domain/entities/bike_value_request.dart';
import '../../domain/entities/shared_ad.dart';
import '../../domain/repositories/shared_ads_repository.dart';
import '../ad_link.dart';
import '../ad_link_model.dart';
import '../bike_value_queries.dart';
import '../bike_value_text.dart';
import '../comparable_years.dart';
import '../shared_ad_text.dart';
import '../typed_ad_history.dart';
import '../widgets/bike_condition_fields.dart';
import '../widgets/bike_value_requests.dart';
import '../widgets/bike_value_result.dart';
import '../widgets/check_ad_source_fields.dart';
import '../widgets/comparable_years_fields.dart';
import '../widgets/shared_ads_inbox.dart';
import '../widgets/typed_ad_fields.dart';

/// Which of the valuation page's three tools it is.
enum ValuationMode {
  /// "Quanto vale a minha mota" (`/worth`).
  worth,

  /// "Comprar no estrangeiro" (`/import`): the value, then the import
  /// calculator above it.
  importing,

  /// "Avaliar um anúncio" (`/check-ad`, N.102).
  checkingAd,
}

/// "Quanto vale a minha mota": the market value of a bike, the price to
/// ask for it and a dealer's trade-in. Anonymous sessions value the
/// collected models; accounts value any make and model: one nobody
/// collects yet is asked for, collected at the next collection, and
/// answered with a notification ([requestId] opens that answer).
/// [ValuationMode.importing] ("Comprar no estrangeiro", `/import`): the
/// same value is what a bike seen abroad is weighed against
/// (`ImportCostCard`, shown first). [ValuationMode.checkingAd] ("Avaliar
/// um anúncio", `/check-ad`, N.102): the form also takes an ad's link
/// ([CheckAdSourceFields]): a stored ad opens at once, else the request
/// collects the model and the run that finds the ad pushes its scores.
/// The link's words choose the model when they name one (N.104). An ad
/// on another site (Facebook Marketplace, CustoJusto…; N.105) is typed
/// instead ([TypedAdFields]): its price and seller with the rest give its
/// value, the cheaper ads we have, the offer plan and the message to the
/// seller. Ads the iPhone shortcut sent (N.110) wait above the form, and
/// "Usar" fills the typed ad with one. What was asked shows below
/// ([BikeValueResult], from `bike_value_queries.dart`).
class const BikeValuePage({
  /// The request to show (`/worth?request=<id>`, from the notification).
  final String? requestId,

  /// Which tool the page is.
  final ValuationMode mode = ValuationMode.worth,

  /// The link the form opens with (`/check-ad?link=…`: an ad shared to
  /// the Android app from the OLX or Standvirtual app, N.103); a link to
  /// another site opens the typed ad (N.110).
  final String? initialLink,
  super.key,
}) extends StatefulWidget {
  /// The oldest year the form takes (as request_bike_value).
  static const firstYear = 1990;

  @override
  State<BikeValuePage> createState() => _BikeValuePageState();
}

/// The dropdown's entry that opens the make and model form.
const _otherModel = '';

class _BikeValuePageState extends State<BikeValuePage> {
  final _repository = getIt<MarketBehaviourRepository>();
  final _catalog = getIt<CatalogRepository>();
  final _signedIn = getIt<SessionCubit>().state.signedIn;
  late Future<List<ModelMarket>> _models = _loadModels();
  List<BikeValueRequest> _requests = const [];
  final _form = GlobalKey<FormState>();
  final _year = TextEditingController();
  final _mileage = TextEditingController();
  final _link = TextEditingController();
  final _price = TextEditingController();
  final _adTitle = TextEditingController();
  final _adText = TextEditingController();
  final _daysListed = TextEditingController();
  final _initialPrice = TextEditingController();
  final _fromYear = TextEditingController();
  final _toYear = TextEditingController();
  String? _motorcycleId;

  /// "O anúncio é de outro site": the ad is typed, not linked (N.105).
  bool _otherSite = false;
  SellerType _seller = SellerType.private;

  /// What the owner says of the bike; it adjusts the value shown, at once,
  /// and is not part of the request.
  BikeCondition _condition = const BikeCondition();

  /// Bumped to reset the dropdown when the make and model form is closed
  /// without a model.
  int _resets = 0;

  /// Models added through "Outra marca ou modelo…" on this visit.
  final _added = <String, String>{};

  /// The ad link whose model was looked for, so each link is read once.
  String? _guessedLink;

  /// The model the link named (N.104); a model the person chose
  /// themselves is never replaced.
  String? _guessedModel;

  /// The ads the iPhone shortcut sent, waiting (N.110).
  List<SharedAd> _sharedAds = const [];

  /// The shared ad the typed form was filled with: its photos are shown
  /// and its title chose the model.
  SharedAd? _usedAd;

  /// What was asked and its value, once "Calcular" was pressed (null when
  /// it opened the ad).
  Future<BikeValueOutcome?>? _outcome;
  String? _shownRequest;

  /// The bike the shown value is for: while set, the form is folded into
  /// one line with "Alterar" and the result comes first (N.188).
  ({String name, int year, int? mileage})? _asked;

  /// The result, scrolled to once it is asked for (N.188).
  final _resultKey = GlobalKey();

  Future<List<ModelMarket>> _loadModels() async {
    final models = await _repository.getTrackedModels();
    return [...models]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  void initState() {
    super.initState();
    _takeLink(widget.initialLink);
    unawaited(_loadRequests());
    unawaited(_loadSharedAds());
    unawaited(_guessModel());
  }

  /// The link the page opened with; one that is not an OLX or Standvirtual
  /// ad (shared from Facebook's app, say) is typed (N.110).
  void _takeLink(String? text) {
    if (text == null) return;
    _link.text = text;
    if (_checkingAd &&
        adLinkOf(text) == null &&
        RegExp(r'https?://\S', caseSensitive: false).hasMatch(text)) {
      _otherSite = true;
    }
  }

  /// Chooses the model the ad's link names (N.104).
  Future<void> _guessModel() async {
    if (!_checkingAd) return;
    final link = adLinkOf(_link.text);
    if (link == null || link == _guessedLink) return;
    _guessedLink = link;
    await _chooseModelFrom(
      adLinkWords(link),
      stillWanted: () => _guessedLink == link,
    );
  }

  /// Chooses the model [words] name: a collected one, else (an account)
  /// one of the sites' lists, found or added as "Outra marca ou modelo…"
  /// does. Nothing fits, it fails, [stillWanted] turns false or the person
  /// chose a model meanwhile: the choice stays as it is.
  Future<void> _chooseModelFrom(
    List<String> words, {
    required bool Function() stillWanted,
  }) async {
    bool mayChoose() =>
        mounted &&
        stillWanted() &&
        (_motorcycleId == null || _motorcycleId == _guessedModel);
    if (!mayChoose()) return;
    try {
      final guess = await modelNamedBy(
        words,
        models: await _models,
        signedIn: _signedIn,
        market: _repository,
        catalog: _catalog,
        mayAdd: mayChoose,
      );
      if (guess == null || !mayChoose()) return;
      final (:id, :name) = guess;
      setState(() {
        _added.putIfAbsent(id, () => name);
        _motorcycleId = id;
        _guessedModel = id;
      });
    } catch (_) {
      // The model is chosen by hand, as before.
    }
  }

  /// The ads the shortcut sent; a failed read shows none (the form still
  /// works by hand).
  Future<void> _loadSharedAds() async {
    if (!_checkingAd || !_signedIn) return;
    try {
      final ads = await getIt<SharedAdsRepository>().waiting();
      if (mounted) setState(() => _sharedAds = ads);
    } catch (_) {
      // None shown.
    }
  }

  /// "Usar": the typed ad's form filled with what [ad] says; the person
  /// checks it and presses "Avaliar". The ad leaves the inbox.
  void _useSharedAd(SharedAd ad) {
    final facts = sharedAdFacts(ad, now: DateTime.now());
    _price.text = facts.price == null ? '' : '${facts.price!.round()}';
    _year.text = facts.year == null ? '' : '${facts.year}';
    _mileage.text = facts.mileage == null ? '' : '${facts.mileage}';
    _daysListed.text = facts.daysListed == null ? '' : '${facts.daysListed}';
    _initialPrice.text = facts.initialPrice == null
        ? ''
        : '${facts.initialPrice!.round()}';
    _adTitle.text = facts.title ?? '';
    _adText.text = facts.description ?? '';
    setState(() {
      _condition = facts.condition;
      _usedAd = ad;
      _otherSite = true;
      _sharedAds = [
        for (final waiting in _sharedAds)
          if (waiting.id != ad.id) waiting,
      ];
      // Another bike: its model is chosen again.
      _motorcycleId = null;
      _guessedModel = null;
      _outcome = null;
      _asked = null;
    });
    showMessage(ScaffoldMessenger.of(context), context.strings.sharedAdUsed);
    unawaited(_dismissSharedAd(ad, shown: false));
    unawaited(
      _chooseModelFrom(facts.words, stillWanted: () => _usedAd?.id == ad.id),
    );
  }

  /// Takes [ad] out of the inbox; when that fails it comes back with the
  /// next read.
  Future<void> _dismissSharedAd(SharedAd ad, {bool shown = true}) async {
    if (shown) {
      setState(
        () => _sharedAds = [
          for (final waiting in _sharedAds)
            if (waiting.id != ad.id) waiting,
        ],
      );
    }
    try {
      await getIt<SharedAdsRepository>().dismiss(ad.id);
    } catch (_) {
      if (shown) await _loadSharedAds();
    }
  }

  /// The account's requests; a failed read leaves the list as it was (it
  /// is only a shortcut to earlier answers).
  Future<void> _loadRequests() async {
    if (!_signedIn) return;
    try {
      final requests = await _repository.getBikeValueRequests();
      if (!mounted) return;
      setState(() => _requests = requests);
      _openRequest(requests);
    } catch (_) {
      // Kept as it was.
    }
  }

  @override
  void didUpdateWidget(BikeValuePage old) {
    super.didUpdateWidget(old);
    if (widget.requestId != old.requestId) unawaited(_loadRequests());
    if (widget.initialLink case final link? when link != old.initialLink) {
      setState(() => _takeLink(link));
      unawaited(_guessModel());
    }
  }

  @override
  void dispose() {
    _year.dispose();
    _mileage.dispose();
    _link.dispose();
    _price.dispose();
    _adTitle.dispose();
    _adText.dispose();
    _daysListed.dispose();
    _initialPrice.dispose();
    _fromYear.dispose();
    _toYear.dispose();
    super.dispose();
  }

  bool get _checkingAd => widget.mode == ValuationMode.checkingAd;
  bool get _importing => widget.mode == ValuationMode.importing;

  int get _lastYear => DateTime.now().year + 1;

  /// The mileage as typed, with thousands separators allowed.
  int? _mileageValue() {
    final digits = _mileage.text.replaceAll(RegExp(r'[\s.]'), '');
    return RegExp(r'^\d+$').hasMatch(digits) ? int.parse(digits) : null;
  }

  /// "Comparar com anúncios de" (N.108): not for a linked ad.
  bool get _comparableYearsShown => !_checkingAd || _otherSite;

  /// The years typed there; null when they are not valid.
  ComparableYears? _comparableYears() => parseComparableYears(
    _fromYear.text,
    _toYear.text,
    first: BikeValuePage.firstYear,
    last: _lastYear,
  );

  /// The typed ad's price, at least [minRealPrice].
  double? _priceValue() {
    final price = Formatters.parsePrice(
      _price.text,
      language: context.language,
    );
    return price != null && price >= minRealPrice ? price : null;
  }

  /// The typed ad's time on sale and earlier price; null when invalid.
  TypedAdHistory? _history() => parseTypedAdHistory(
    _daysListed.text,
    _initialPrice.text,
    price: _priceValue(),
    language: context.language,
  );

  /// The models to choose from: the collected ones, those of the account's
  /// requests and those added now, by id.
  Map<String, String> _choices(
    List<ModelMarket> models,
    List<BikeValueRequest> requests,
  ) {
    final choices = {
      for (final m in models) m.motorcycleId: m.name,
      for (final r in requests) r.motorcycleId: r.name,
      ..._added,
    };
    final sorted = choices.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return Map.fromEntries(sorted);
  }

  /// Opens the request the notification named, once.
  void _openRequest(List<BikeValueRequest> requests) {
    final id = widget.requestId;
    if (id == null || id == _shownRequest) return;
    for (final request in requests) {
      if (request.id == id) {
        _shownRequest = id;
        _show(request);
      }
    }
  }

  /// Fills the form with [request] and shows its value or that it waits;
  /// an ad check whose ad was found opens the ad.
  void _show(BikeValueRequest request) {
    if (request.adListingId case final listing? when !request.waiting) {
      unawaited(
        context.push(
          AppRoutes.listingDetail(listing),
          extra: AppRoutes.fromCheckAd,
        ),
      );
      return;
    }
    if (request.adUrl case final url?) _link.text = url;
    _year.text = '${request.year}';
    _mileage.text = request.mileage?.toString() ?? '';
    setState(() {
      _added.putIfAbsent(request.motorcycleId, () => request.name);
      _motorcycleId = request.motorcycleId;
      _outcome = loadBikeValue(
        _repository,
        _catalog,
        request.motorcycleId,
        request.name,
        year: request.year,
        mileage: request.mileage,
        waiting: request.waiting,
        ad: request.isAd,
      );
    });
    _foldOnto(request.name, request.year, request.mileage);
  }

  /// Folds the form into the asked bike's line and scrolls to the result
  /// (N.188); an ad that opened instead (no outcome) unfolds it again.
  void _foldOnto(String name, int year, int? mileage) {
    final outcome = _outcome;
    setState(() => _asked = (name: name, year: year, mileage: mileage));
    if (outcome != null) {
      unawaited(
        outcome.then<void>((value) {
          if (value == null && mounted && identical(outcome, _outcome)) {
            setState(() => _asked = null);
          }
        }, onError: (Object _) {}),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final result = _resultKey.currentContext;
      if (result == null || !result.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          result,
          duration: MediaQuery.disableAnimationsOf(result)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Future<BikeValueOutcome> _ask(
    String motorcycleId,
    String name, {
    required int year,
    required int? mileage,
    TypedAdFacts? typed,
    ComparableYears years = (from: null, to: null),
  }) async {
    if (!_signedIn) {
      return await loadBikeValue(
        _repository,
        _catalog,
        motorcycleId,
        name,
        year: year,
        mileage: mileage,
        typed: typed,
        years: years,
      );
    }
    final asked = await _repository.requestBikeValue(
      motorcycleId,
      year: year,
      mileage: mileage,
    );
    await _loadRequests();
    return await loadBikeValue(
      _repository,
      _catalog,
      motorcycleId,
      name,
      year: year,
      mileage: mileage,
      waiting: !asked.ready,
      typed: typed,
      years: years,
    );
  }

  /// "Avaliar": the stored ad opens at once (null outcome); else the
  /// request waits for the collection (an anonymous session is asked to
  /// sign in: it can't be told when the ad is found).
  Future<BikeValueOutcome?> _checkAd(
    String url,
    String motorcycleId,
    String name, {
    required int year,
    required int? mileage,
  }) async {
    String? listing;
    var waiting = true;
    if (_signedIn) {
      final asked = await _repository.requestAdCheck(
        url,
        motorcycleId: motorcycleId,
        year: year,
        mileage: mileage,
      );
      listing = asked.listingId;
      await _loadRequests();
    } else {
      listing = await _repository.listingForAd(url);
      waiting = false;
    }
    if (listing != null) {
      if (mounted) {
        unawaited(
          context.push(
            AppRoutes.listingDetail(listing),
            extra: AppRoutes.fromCheckAd,
          ),
        );
      }
      return null;
    }
    return await loadBikeValue(
      _repository,
      _catalog,
      motorcycleId,
      name,
      year: year,
      mileage: mileage,
      waiting: waiting,
      ad: true,
      signIn: !waiting,
    );
  }

  void _calculate(Map<String, String> choices) {
    // Folded ("Tentar de novo"), the form isn't built: what it would
    // check is checked here, and anything amiss opens it again (N.188).
    if (_form.currentState case final form?) {
      if (!form.validate()) return;
    } else if (!_foldedFormValid()) {
      setState(() => _asked = null);
      return;
    }
    final id = _motorcycleId!;
    final year = int.parse(_year.text.trim());
    final mileage = _mileage.text.trim().isEmpty ? null : _mileageValue();
    // Hidden for a linked ad, whose ad is scored as it is stored.
    final years = _comparableYearsShown
        ? _comparableYears()!
        : (from: null, to: null);
    if (_checkingAd && _otherSite) {
      final typed = (
        motorcycleId: id,
        price: _priceValue()!,
        seller: _seller,
        title: _adTitle.text.trim().isEmpty ? null : _adTitle.text.trim(),
        description: _adText.text.trim().isEmpty ? null : _adText.text.trim(),
        daysListed: _history()!.daysListed,
        initialPrice: _history()!.initialPrice,
      );
      setState(() {
        _added.putIfAbsent(id, () => choices[id]!);
        _outcome = _ask(
          id,
          choices[id]!,
          year: year,
          mileage: mileage,
          typed: typed,
          years: years,
        );
      });
      _foldOnto(choices[id]!, year, mileage);
      return;
    }
    if (_checkingAd) {
      final url = adLinkOf(_link.text)!;
      setState(() {
        _added.putIfAbsent(id, () => choices[id]!);
        _outcome = _checkAd(
          url,
          id,
          choices[id]!,
          year: year,
          mileage: mileage,
        );
      });
      _foldOnto(choices[id]!, year, mileage);
      return;
    }
    setState(() {
      _added.putIfAbsent(id, () => choices[id]!);
      _outcome = _ask(
        id,
        choices[id]!,
        year: year,
        mileage: mileage,
        years: years,
      );
    });
    _foldOnto(choices[id]!, year, mileage);
  }

  /// What the form's validators check, for a retry while it is folded
  /// (a request opened from "Os seus pedidos" was never validated).
  bool _foldedFormValid() {
    final year = int.tryParse(_year.text.trim());
    return _motorcycleId != null &&
        _motorcycleId != _otherModel &&
        year != null &&
        year >= BikeValuePage.firstYear &&
        year <= _lastYear &&
        (_mileage.text.trim().isEmpty || _mileageValue() != null) &&
        (!_comparableYearsShown || _comparableYears() != null) &&
        switch ((_checkingAd, _otherSite)) {
          (true, true) => _priceValue() != null && _history() != null,
          (true, false) => adLinkOf(_link.text) != null,
          _ => true,
        };
  }

  /// "Outra marca ou modelo…": the make and model form, then the catalog
  /// model for it (added when new, not followed).
  Future<void> _pickOther() async {
    final picked = await showAddModelSheet(context, _catalog, forValue: true);
    if (!mounted) return;
    if (picked == null) {
      setState(() => _resets++);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.strings.bikeValueCouldNotUseModel;
    try {
      final id = await _repository.bikeValueModel(
        brand: picked.brand,
        model: picked.model,
        olxSearch: picked.olxSearch,
        standvirtualSearch: picked.standvirtualSearch,
        engineCcMin: picked.engineCcMin,
        engineCcMax: picked.engineCcMax,
      );
      if (!mounted) return;
      setState(() {
        _added[id] = '${picked.brand} ${picked.model}';
        _motorcycleId = id;
      });
    } catch (_) {
      if (mounted) setState(() => _resets++);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The title is the page's heading (PageIntro), as on the tabs.
      appBar: AppBar(leading: const PageBackButton()),
      body: TrackedModelsBuilder(
        future: _models,
        allowEmpty: _signedIn,
        onRetry: () => setState(() => _models = _loadModels()),
        builder: (context, models) {
          final choices = _choices(models, _requests);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              PageIntro(
                title: _checkingAd
                    ? context.strings.checkAdTitle
                    : _importing
                    ? context.strings.importPageTitle
                    : context.strings.bikeValueTitle,
                description: switch ((_importing, _signedIn)) {
                  _ when _checkingAd => context.strings.checkAdIntro,
                  (true, _) => context.strings.importPageIntro,
                  (false, true) => context.strings.bikeValueIntroAnyModel,
                  (false, false) => context.strings.bikeValueIntro,
                },
              ),
              const SizedBox(height: 20),
              if (_sharedAds.isNotEmpty) ...[
                SharedAdsInbox(
                  ads: _sharedAds,
                  onUse: _useSharedAd,
                  onDismiss: (ad) => unawaited(_dismissSharedAd(ad)),
                ),
                const SizedBox(height: 16),
              ],
              if (_asked case final asked?)
                _AskedBike(
                  line: askedBikeLine(
                    asked.name,
                    asked.year,
                    asked.mileage,
                    language: context.language,
                  ),
                  onChange: () => setState(() => _asked = null),
                )
              else
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: _formFields(context, choices),
                  ),
                ),
              const SizedBox(height: 16),
              if (_outcome case final outcome?)
                BikeValueResult(
                  // Kept as the list's other children come and go, and
                  // scrolled to when asked for (N.188).
                  key: _resultKey,
                  outcome: outcome,
                  condition: _condition,
                  importing: _importing,
                  onRetry: () => _calculate(choices),
                ),
              if (_requests.isNotEmpty)
                BikeValueRequests(requests: _requests, onTap: _show),
            ],
          );
        },
      ),
    );
  }

  Widget _formFields(BuildContext context, Map<String, String> choices) {
    final strings = context.strings;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_checkingAd)
            CheckAdSourceFields(
              otherSite: _otherSite,
              onOtherSite: (value) => setState(() => _otherSite = value),
              signedIn: _signedIn,
              photos: _usedAd?.photos ?? const [],
              link: _link,
              onLinkChanged: () => unawaited(_guessModel()),
            ),
          DropdownButtonFormField<String>(
            // Rebuilt when a model is picked from outside the dropdown.
            key: ValueKey((_motorcycleId, _resets)),
            initialValue: _motorcycleId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: strings.model,
              helperText:
                  _motorcycleId != null && _motorcycleId == _guessedModel
                  ? (_otherSite && _usedAd != null
                        ? strings.checkAdModelFromTitle
                        : strings.checkAdModelFromLink)
                  : null,
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final MapEntry(:key, :value) in choices.entries)
                DropdownMenuItem(value: key, child: Text(value)),
              if (_signedIn)
                DropdownMenuItem(
                  value: _otherModel,
                  child: Text(strings.bikeValueOtherModel),
                ),
            ],
            validator: (value) => value == null || value == _otherModel
                ? strings.chooseModel
                : null,
            onChanged: (value) {
              if (value == _otherModel) {
                unawaited(_pickOther());
              } else {
                setState(() => _motorcycleId = value);
              }
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _year,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: strings.yearLabel,
              border: const OutlineInputBorder(),
            ),
            validator: (text) {
              final year = int.tryParse(text?.trim() ?? '');
              return year == null ||
                      year < BikeValuePage.firstYear ||
                      year > _lastYear
                  ? strings.bikeValueYearInvalid(
                      first: BikeValuePage.firstYear,
                      last: _lastYear,
                    )
                  : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _mileage,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: strings.bikeValueMileage,
              border: const OutlineInputBorder(),
            ),
            validator: (text) =>
                (text?.trim() ?? '').isEmpty || _mileageValue() != null
                ? null
                : strings.bikeValueMileageInvalid,
          ),
          if (_checkingAd && _otherSite) ...[
            const SizedBox(height: 12),
            TypedAdFields(
              price: _price,
              daysListed: _daysListed,
              initialPrice: _initialPrice,
              title: _adTitle,
              text: _adText,
              seller: _seller,
              onSeller: (seller) => setState(() => _seller = seller),
              priceValid: () => _priceValue() != null,
              historyValid: () => _history() != null,
            ),
          ],
          if (_comparableYearsShown) ...[
            const SizedBox(height: 16),
            ComparableYearsFields(
              from: _fromYear,
              to: _toYear,
              first: BikeValuePage.firstYear,
              last: _lastYear,
            ),
          ],
          const SizedBox(height: 20),
          BikeConditionFields(
            condition: _condition,
            onChanged: (condition) => setState(() => _condition = condition),
            askImported: _checkingAd && _otherSite,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _calculate(choices),
            icon: Icon(
              _checkingAd ? Icons.manage_search : Icons.calculate_outlined,
            ),
            label: Text(
              _checkingAd ? strings.checkAdButton : strings.bikeValueCalculate,
            ),
          ),
        ],
      ),
    );
  }
}

/// The folded form (N.188): the bike the value is for, and "Alterar" to
/// open the form again with what was typed.
class const _AskedBike({
  required final String line,
  required final VoidCallback onChange,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(line, style: Theme.of(context).textTheme.titleSmall),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onChange, child: Text(context.strings.change)),
        ],
      ),
    ),
  );
}
