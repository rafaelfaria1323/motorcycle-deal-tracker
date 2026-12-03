import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../domain/entities/rider_profile.dart';

/// A licence as the first minute shows it (its official name, the same in
/// both languages).
String licenceLabel(RiderLicence licence) => switch (licence) {
  .a1 => 'A1',
  .a2 => 'A2',
  .a => 'A',
};

/// A budget choice: "Até 5000 €", or "Qualquer" for none.
String budgetLabel(int? budget, {required AppLanguage language}) {
  final strings = language.messages;
  return budget == null
      ? strings.any
      : strings.firstMinuteBudgetUpTo(
          price: Formatters.price(budget.toDouble(), language: language),
        );
}
