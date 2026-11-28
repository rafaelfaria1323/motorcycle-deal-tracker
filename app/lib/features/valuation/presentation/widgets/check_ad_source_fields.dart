import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../ad_link.dart';
import 'shared_ads_inbox.dart';

/// "Avaliar um anúncio"'s first fields: whether the ad is on another site
/// and typed ([otherSite], N.105), with the iPhone shortcut's page for a
/// signed-in account and the [photos] of the shared ad that filled it
/// (N.110), or else the ad's [link] (N.102), [onLinkChanged] as it is
/// typed.
class const CheckAdSourceFields({
  required final bool otherSite,
  required final ValueChanged<bool> onOtherSite,
  required final bool signedIn,
  required final List<String> photos,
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
        if (otherSite && signedIn)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.adShortcut),
              icon: const Icon(Icons.ios_share),
              label: Text(strings.checkAdShortcutLink),
            ),
          ),
        if (otherSite && photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          SharedAdPhotos(photos: photos),
        ],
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
