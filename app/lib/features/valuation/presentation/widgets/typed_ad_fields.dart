import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../../../listings/domain/entities/listing.dart';
import '../typed_ad_history.dart';

/// The fields of an ad typed by hand ("O anúncio é de outro site", N.105):
/// its price, the seller, how long it has been on sale and its price
/// before a drop (N.109), its title and its text. [priceValid] and
/// [historyValid] say whether the page reads the price and the history.
class const TypedAdFields({
  required final TextEditingController price,
  required final TextEditingController daysListed,
  required final TextEditingController initialPrice,
  required final TextEditingController title,
  required final TextEditingController text,
  required final SellerType seller,
  required final ValueChanged<SellerType> onSeller,
  required final bool Function() priceValid,
  required final bool Function() historyValid,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: strings.askingPriceLabel,
            suffixText: '€',
            border: const OutlineInputBorder(),
          ),
          validator: (_) => priceValid() ? null : strings.checkAdPriceInvalid,
        ),
        const SizedBox(height: 12),
        SegmentedButton<SellerType>(
          segments: [
            ButtonSegment(
              value: SellerType.private,
              label: Text(strings.private),
            ),
            ButtonSegment(
              value: SellerType.dealer,
              label: Text(strings.checkAdDealer),
            ),
          ],
          selected: {seller},
          onSelectionChanged: (picked) => onSeller(picked.single),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: daysListed,
          // "5 semanas" as well as days.
          keyboardType: TextInputType.text,
          decoration: InputDecoration(
            labelText: strings.checkAdDaysListed,
            helperText: strings.checkAdDaysListedHelper,
            helperMaxLines: 3,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          validator: (_) => typedAdDaysValue(daysListed.text) == null
              ? strings.checkAdDaysListedInvalid
              : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: initialPrice,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: strings.checkAdInitialPrice,
            helperText: strings.checkAdInitialPriceHelper,
            helperMaxLines: 3,
            errorMaxLines: 3,
            suffixText: '€',
            border: const OutlineInputBorder(),
          ),
          // A time on sale that doesn't read is that field's error.
          validator: (_) =>
              !historyValid() && typedAdDaysValue(daysListed.text) != null
              ? strings.checkAdInitialPriceInvalid
              : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: title,
          decoration: InputDecoration(
            labelText: strings.checkAdTitleLabel,
            helperText: strings.checkAdTitleHelper,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: text,
          keyboardType: TextInputType.multiline,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: strings.checkAdTextLabel,
            helperText: strings.checkAdTextHelper,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}
