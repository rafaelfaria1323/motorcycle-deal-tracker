import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/state_message.dart';
import '../../domain/repositories/favourite_shares_repository.dart';

/// A shared list's link (16.11, `/#/share?code=…`, opened from a
/// message): signed in, it asks first, because the list's owner then sees
/// this account's email (N.153: a link opened by a redirect accepted it
/// unseen); a yes opens the list and uses the link up. Signed out, it asks
/// to sign in first (Mais › Conta), the link still waiting.
class const AcceptSharePage({required final String code, super.key})
    extends StatefulWidget {
  @override
  State<AcceptSharePage> createState() => _AcceptSharePageState();
}

class _AcceptSharePageState extends State<AcceptSharePage> {
  String? _account;
  Future<String>? _accepted;

  /// A new account (or none) forgets an answer given for another one.
  void _follow(SessionState session) {
    final account = session.signedIn ? session.userId : null;
    if (account == _account) return;
    _account = account;
    _accepted = null;
  }

  void _accept() {
    final account = _account;
    if (account == null) return;
    final accepted = getIt<FavouriteSharesRepository>().accept(
      widget.code.trim(),
    );
    setState(() => _accepted = accepted);
    // A failure shows through the FutureBuilder below.
    unawaited(
      accepted.then((owner) {
        if (mounted && account == _account) {
          context.go(AppRoutes.sharedFavourites(owner));
        }
      }, onError: (Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const PageBackButton(fallback: AppRoutes.favourites),
      title: Text(context.strings.sharedListTitle),
    ),
    body: BlocBuilder<SessionCubit, SessionState>(
      bloc: getIt<SessionCubit>(),
      builder: (context, session) {
        _follow(session);
        final accepted = _accepted;
        if (!session.signedIn) {
          return StateMessage(
            icon: Icons.account_circle_outlined,
            title: context.strings.signInToSeeSharedList,
            actionLabel: context.strings.signIn,
            onAction: () => context.go(AppRoutes.more),
          );
        }
        if (accepted == null) {
          return StateMessage(
            icon: Icons.group_outlined,
            title: context.strings.shareLinkConfirm,
            // A short question, then what accepting means (N.192).
            message: context.strings.shareLinkConfirmMessage,
            actionLabel: context.strings.showSharedList,
            onAction: _accept,
          );
        }
        return FutureBuilder<String>(
          future: accepted,
          builder: (context, snapshot) {
            if (snapshot.error case final error?) {
              return StateMessage(
                icon: Icons.link_off,
                title: switch (error) {
                  PostgrestException(code: '22023') =>
                    context.strings.shareLinkOwn,
                  PostgrestException(code: 'P0002') =>
                    context.strings.shareLinkUnavailable,
                  _ => context.strings.couldNotLoadSharedList,
                },
                actionLabel: context.strings.openApp,
                onAction: () => context.go(AppRoutes.favourites),
              );
            }
            return const Center(child: CircularProgressIndicator());
          },
        );
      },
    ),
  );
}
