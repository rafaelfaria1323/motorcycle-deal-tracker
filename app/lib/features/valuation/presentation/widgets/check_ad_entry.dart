import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';

/// "Avaliar um anúncio" as Ofertas' first action, in its top bar (N.195):
/// a labelled button, or the icon alone when the bar is narrow or the text
/// enlarged.
class const CheckAdEntry({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    void open() => context.push(AppRoutes.checkAd);
    const icon = Icon(Icons.manage_search);
    final roomy =
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(16) <= 20;
    return roomy
        ? TextButton.icon(
            onPressed: open,
            icon: icon,
            label: Text(context.strings.checkAdAction),
          )
        : IconButton(
            onPressed: open,
            icon: icon,
            tooltip: context.strings.checkAdTitle,
          );
  }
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
