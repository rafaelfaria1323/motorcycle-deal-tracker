import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/localizations.dart';
import '../ad_link.dart';

/// "Avaliar um anúncio"'s first fields: whether the ad is on another site
/// and typed ([otherSite], N.105), or else the ad's [link] (N.102),
/// [onLinkChanged] as it is typed.
class const CheckAdSourceFields({
  required final bool otherSite,
  required final ValueChanged<bool> onOtherSite,
  required final TextEditingController link,
  required final VoidCallback onLinkChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.checkAdOtherSite),
          subtitle: Text(strings.checkAdOtherSiteHint),
          value: otherSite,
          onChanged: onOtherSite,
        ),
        const SizedBox(height: 8),
        if (!otherSite) ...[
          TextFormField(
            controller: link,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: strings.checkAdLink,
              hintText: strings.checkAdLinkHint,
              border: const OutlineInputBorder(),
            ),
            validator: (text) => adLinkOf(text ?? '') == null
                ? strings.checkAdLinkInvalid
                : null,
            onChanged: (_) => onLinkChanged(),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
