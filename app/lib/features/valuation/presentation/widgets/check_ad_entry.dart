import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';

/// "Avaliar um anúncio" as Ofertas' first action (N.195): people often
/// arrive with an ad they already found, so the way in is a tap away
/// rather than a row in Mais.
class const CheckAdEntry({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: ListTile(
      leading: const Icon(Icons.manage_search),
      title: Text(context.strings.checkAdTitle),
      subtitle: Text(context.strings.checkAdSubtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(AppRoutes.checkAd),
    ),
  );
}

/// On an ad opened by a shared link, for a visitor without an account
/// (N.195): whoever was sent an ad often has another in mind.
class const CheckAnotherAdCard({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SectionCard(
    title: context.strings.checkAdAnotherTitle,
    children: [
      Text(context.strings.checkAdAnotherBody),
      const SizedBox(height: 12),
      FilledButton.tonalIcon(
        onPressed: () => context.push(AppRoutes.checkAd),
        icon: const Icon(Icons.manage_search),
        label: Text(context.strings.checkAdTitle),
      ),
    ],
  );
}
