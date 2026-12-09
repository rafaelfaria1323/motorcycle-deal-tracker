import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import 'import_cost.dart';

enum ImportLineKind { cost, comparison, vat }

typedef ImportLine = ({ImportLineKind kind, String text});

/// What to say about a bike bought abroad: its cost on the road here, how
/// it compares with the listing's [asking] price and, for a bike that may
/// count as new, that the VAT is then paid here (an unknown [year] says
/// nothing of it).
List<ImportLine> importCostLines(
  ImportCost cost, {
  required double asking,
  required int? year,
  required int? mileage,
  required DateTime now,
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  String price(double amount) => Formatters.price(amount, language: language);
  return [
    (
      kind: ImportLineKind.cost,
      text: messages.importCostTotal(
        total: price(cost.total),
        price: price(cost.price),
        isv: price(cost.isv),
        legalisation: price(cost.legalisation),
        transport: price(cost.transport),
      ),
    ),
    (
      kind: ImportLineKind.comparison,
      text: asking >= cost.total
          ? messages.importCostCheaperThanAd(
              asking: price(asking),
              saving: price(asking - cost.total),
              percent: Formatters.percent(
                (asking - cost.total) / asking * 100,
                language: language,
              ),
            )
          : messages.importCostDearerThanAd(
              asking: price(asking),
              extra: price(cost.total - asking),
            ),
    ),
    if (year != null && mayBeNewForVat(year: year, mileage: mileage, now: now))
      (kind: ImportLineKind.vat, text: messages.importCostVat),
  ];
}

/// The sheet's footnote: where the amounts come from.
String importCostNote({AppLanguage language = .portuguese}) =>
    language.messages.importCostNote(
      legalisation: Formatters.price(
        importInspection + importRegistration + importPlates,
        language: language,
      ),
      year: isvTableYear.toString(),
    );
