import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/injection.dart';
import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/auth/account_sheet.dart';
import '../../../core/auth/session_cubit.dart';
import '../../../core/widgets/page_intro.dart';
import '../../collector_status/presentation/collection_line_tile.dart';
import '../domain/accounts_repository.dart';
import 'admin_tiles.dart';
import 'android_app_tile.dart';
import 'home_place_tile.dart';
import 'language_tile.dart';
import 'listing_card_preferences_tile.dart';
import 'push_tile.dart';
import 'share_app_tile.dart';
import '../../../core/localization/localizations.dart';
import '../../../core/widgets/settings_icon.dart';

/// Everything that is not a list of offers: the account, the person's own
/// lists and settings, the tools, notifications, the app, one line on the
/// data collection and, for admins only, "Administração".
class const MorePage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.more)),
      // Rebuilt on sign-in and sign-out; another account asks again
      // whether it is an admin.
      body: BlocBuilder<SessionCubit, SessionState>(
        bloc: getIt<SessionCubit>(),
        builder: (context, session) => _MoreBody(
          key: ValueKey((session.userId, session.signedIn)),
          session: session,
        ),
      ),
    );
  }
}

class const _MoreBody({required final SessionState session, super.key})
    extends StatefulWidget {
  @override
  State<_MoreBody> createState() => _MoreBodyState();
}

class _MoreBodyState extends State<_MoreBody> {
  late final Future<bool> _admin = widget.session.signedIn
      ? getIt<AccountsRepository>().isAdmin().catchError((Object _) => false)
      : Future.syncValue(false);

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final signedIn = session.signedIn;

    return FutureBuilder<bool>(
      future: _admin,
      builder: (context, snapshot) {
        final admin = snapshot.data ?? false;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: PageIntro(
                    title: context.strings.yourGarage,
                    description:
                        context.strings.yourAccountModelsYouFollowAndToolsTo,
                  ),
                ),
                // The collection's state first, as Stitch's status card.
                _Header(context.strings.dataCollection),
                _Group(children: [CollectionLineTile(admin: admin)]),
                _Header(context.strings.account),
                _Group(
                  children: [
                    // Lined up with the group's other tiles; the address on
                    // one line (a long one wrapped mid-word, "gmail.co / m").
                    ListTile(
                      leading: const SettingsIcon(Icons.person_outline),
                      title: Text(
                        signedIn
                            ? session.email ?? context.strings.signedIn
                            : context.strings.notSignedIn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        signedIn
                            ? context.strings.accountAndSignIn
                            : context
                                  .strings
                                  .signInToAccessYourSearchesAndAlerts,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showAccountSheet(context),
                    ),
                    const LanguageTile(),
                  ],
                ),
                _Header(context.strings.personal),
                _Group(
                  children: [
                    ListTile(
                      leading: const SettingsIcon(Icons.two_wheeler),
                      title: Text(context.strings.followedModels),
                      subtitle: Text(
                        signedIn
                            ? context
                                  .strings
                                  .whichModelsToCollectFromWhichYearYour
                            : context.strings.availableWhenSignedIn,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: signedIn,
                      onTap: () => context.push(AppRoutes.models),
                    ),
                    ListTile(
                      leading: const SettingsIcon(Icons.summarize_outlined),
                      title: Text(context.strings.weeklySummary),
                      subtitle: Text(
                        signedIn
                            ? context
                                  .strings
                                  .newListingsPriceDropsAndBestDealsFrom
                            : context.strings.availableWhenSignedIn,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: signedIn,
                      onTap: () => context.push(AppRoutes.summary),
                    ),
                    ListTile(
                      leading: const SettingsIcon(Icons.garage_outlined),
                      title: Text(context.strings.myBike),
                      subtitle: Text(
                        signedIn
                            ? context.strings.myBikeSubtitle
                            : context.strings.availableWhenSignedIn,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: signedIn,
                      onTap: () => context.push(AppRoutes.myBike),
                    ),
                    const HomePlaceTile(),
                    ListingCardPreferencesTile(signedIn: signedIn),
                  ],
                ),
                _Header(context.strings.tools),
                _Group(
                  children: [
                    ListTile(
                      leading: const SettingsIcon(Icons.leaderboard_outlined),
                      title: Text(context.strings.marketByModel),
                      subtitle: Text(context.strings.marketPageSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.modelMarket),
                    ),
                    ListTile(
                      leading: const SettingsIcon(
                        Icons.price_check,
                        strong: true,
                      ),
                      title: Text(context.strings.bikeValueTitle),
                      subtitle: Text(context.strings.bikeValueSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.bikeValue),
                    ),
                    ListTile(
                      leading: const SettingsIcon(Icons.manage_search),
                      title: Text(context.strings.checkAdTitle),
                      subtitle: Text(context.strings.checkAdSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.checkAd),
                    ),
                    if (signedIn)
                      ListTile(
                        leading: const SettingsIcon(Icons.ios_share),
                        title: Text(context.strings.adShortcutTitle),
                        subtitle: Text(context.strings.adShortcutSubtitle),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.adShortcut),
                      ),
                    ListTile(
                      leading: const SettingsIcon(
                        Icons.local_shipping_outlined,
                      ),
                      title: Text(context.strings.importPageTitle),
                      subtitle: Text(context.strings.importPageSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.importBike),
                    ),
                  ],
                ),
                _Header(context.strings.notifications),
                _Group(
                  children: [PushTile(signedIn: signedIn, admin: admin)],
                ),
                _Header(context.strings.theApp),
                _Group(
                  children: [
                    ListTile(
                      leading: const SettingsIcon(Icons.fact_check_outlined),
                      title: Text(context.strings.accuracyTitle),
                      subtitle: Text(context.strings.accuracySubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(AppRoutes.accuracy),
                    ),
                    ShareAppTile(admin: admin),
                    if (AndroidAppTile.shown) const AndroidAppTile(),
                  ],
                ),
                if (admin) ...[
                  _Header(context.strings.administration),
                  const _Group(children: [AdminTiles()]),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}

class const _Header(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Semantics(
        header: true,
        child: Text(text, style: AppTheme.sectionLabel(context)),
      ),
    );
  }
}

/// One rounded card per section, as in the iPhone's settings, with a
/// hairline between its rows.
class const _Group({required final List<Widget> children})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(height: 1),
            child,
          ],
        ],
      ),
    );
  }
}
