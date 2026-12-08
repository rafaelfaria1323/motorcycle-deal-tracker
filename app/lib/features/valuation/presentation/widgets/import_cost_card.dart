import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/tool_row.dart';
import '../import_cost.dart';
import '../import_cost_text.dart';
import 'calculator_field.dart';

/// "E se a comprar no estrangeiro?" on "Quanto vale a minha mota?" when
/// importing: the [ImportCalculator] in a card.
class const ImportCostCard({
  required final double? estimate,
  required final int? year,
  required final int? mileage,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SectionCard(
    title: context.strings.importCostTitle,
    footnote: importCostNote(language: context.language),
    children: [
      ImportCalculator(estimate: estimate, year: year, mileage: mileage),
    ],
  );
}

/// The same question on an ad's Mercado tab, as one line that opens the
/// [ImportCalculator] in a sheet (N.218): it is about buying elsewhere,
/// not about the ad (F.4).
class const ImportCostRow({
  required final double estimate,
  required final int? year,
  required final int? mileage,
  required final int? engineCc,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return ToolRow(
      icon: Icons.local_shipping_outlined,
      title: strings.importCostTitle,
      subtitle: Text(strings.importCostFolded),
      onTap: () => unawaited(
        showToolSheet(
          context,
          title: strings.importCostTitle,
          footnote: importCostNote(language: context.language),
          builder: (_) => ImportCalculator(
            estimate: estimate,
            year: year,
            mileage: mileage,
            engineCc: engineCc,
            against: .listing,
          ),
        ),
      ),
    );
  }
}

/// The calculator: the same bike seen in Spain, France or Germany, its
/// price there and engine size, gives its cost on the road here against
/// [estimate]: the value of the bike here (null with too few listings)
/// or, [against] a listing, its asking price. Worked out as the person
/// types; nothing is saved.
class const ImportCalculator({
  required final double? estimate,
  required final int? year,
  required final int? mileage,
  final ImportComparison against = ImportComparison.value,

  /// The model's engine size, filled in for the person (it can be changed).
  final int? engineCc,
  super.key,
}) extends StatefulWidget {
  @override
  State<ImportCalculator> createState() => _ImportCalculatorState();
}

class _ImportCalculatorState extends State<ImportCalculator> {
  final _price = TextEditingController();
  late final _engineCc = TextEditingController(
    text: widget.engineCc?.toString() ?? '',
  );
  final _transport = TextEditingController();
  ImportCountry _country = ImportCountry.spain;

  @override
  void dispose() {
    _price.dispose();
    _engineCc.dispose();
    _transport.dispose();
    super.dispose();
  }

  /// The cost once the price and the engine size are typed; null before.
  ImportCost? _cost() {
    final price = parseWholeAmount(_price.text);
    final engineCc = parseWholeAmount(_engineCc.text);
    if (price == null || price == 0 || engineCc == null || engineCc == 0) {
      return null;
    }
    return importCost(
      price: price.toDouble(),
      engineCc: engineCc,
      country: _country,
      transport: parseWholeAmount(_transport.text)?.toDouble(),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required String suffix,
    String? helper,
  }) => CalculatorField(
    controller: controller,
    label: label,
    suffix: suffix,
    helper: helper,
    onChanged: () => setState(() {}),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final cost = _cost();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(switch (widget.against) {
          ImportComparison.value => strings.importCostIntro,
          ImportComparison.listing => strings.importCostIntroAd,
        }),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<ImportCountry>(
            initialValue: _country,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: strings.importCostCountry,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final country in ImportCountry.values)
                DropdownMenuItem(
                  value: country,
                  child: Text(switch (country) {
                    ImportCountry.spain => strings.importCountrySpain,
                    ImportCountry.france => strings.importCountryFrance,
                    ImportCountry.germany => strings.importCountryGermany,
                  }),
                ),
            ],
            onChanged: (country) {
              if (country != null) setState(() => _country = country);
            },
          ),
        ),
        _field(_price, strings.importCostPrice, suffix: '€'),
        _field(_engineCc, strings.importCostEngineCc, suffix: 'cc'),
        _field(
          _transport,
          strings.importCostTransport,
          suffix: '€',
          helper: strings.importCostTransportHint(
            amount: _country.transport.round().toString(),
          ),
        ),
        if (cost != null)
          for (final line in importCostLines(
            cost,
            estimate: widget.estimate,
            year: widget.year,
            mileage: widget.mileage,
            now: DateTime.now(),
            against: widget.against,
            language: context.language,
          ))
            BulletLine(line.text, icon: _icons[line.kind]),
      ],
    );
  }
}

const _icons = {
  ImportLineKind.cost: Icons.local_shipping_outlined,
  ImportLineKind.comparison: Icons.compare_arrows,
  ImportLineKind.vat: Icons.warning_amber_outlined,
};
