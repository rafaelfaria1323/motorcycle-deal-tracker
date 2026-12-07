import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../domain/entities/dealer_reliability.dart';
import '../dealer_text.dart';
import '../../../../core/localization/localizations.dart';

/// "O stand" as one line (N.217): the dealer's name and how many kinds of
/// warning sign its ads show, the icon in the error colour when any; a tap
/// opens the dealer's page (N.72), whose top has every figure. Only for
/// dealers (private sellers' names are never stored).
class const DealerRow({
  required final DealerReliability dealer,
  required final String name,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ToolRow(
    icon: Icons.storefront_outlined,
    iconColor: dealerWarningCount(dealer) > 0
        ? Theme.of(context).colorScheme.error
        : null,
    title: context.strings.theDealer,
    subtitle: Text(dealerRowLine(dealer, language: context.language)),
    onTap: () => unawaited(context.push(AppRoutes.dealer(name))),
  );
}

/// The dealer's headline and one line per warning sign: the ad's "O stand"
/// and the top of the dealer's page.
class const DealerFigures({required final DealerReliability dealer, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(dealerHeadline(dealer, language: context.language)),
        const SizedBox(height: 8),
        for (final line in dealerLines(dealer, language: context.language))
          BulletLine(line),
      ],
    );
  }
}
