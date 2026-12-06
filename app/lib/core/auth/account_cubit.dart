import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/settings/domain/accounts_repository.dart';
import '../../features/settings/domain/push_repository.dart';
import '../platform/push.dart';
import 'session_bootstrap.dart';

class AccountFailure extends Equatable {
  const AccountFailure.auth(this.code, this.message);

  const AccountFailure.credentialsRequired()
    : code = 'missing_credentials',
      message = '';

  /// The only admin left can't delete their account (N.209).
  const AccountFailure.onlyAdmin() : code = 'only_admin', message = '';

  /// Deleting the account failed for another reason.
  const AccountFailure.deleteFailed() : code = 'delete_failed', message = '';

  final String? code;
  final String message;

  @override
  List<Object?> get props => [code, message];
}

class const AccountState({
  final bool busy = false,
  final bool done = false,

  /// Done by deleting the account (N.209), so the sheet can say so.
  final bool deleted = false,
  final AccountFailure? error,
}) extends Equatable {
  @override
  List<Object?> get props => [busy, done, deleted, error];
}

class AccountCubit extends Cubit<AccountState> {
  AccountCubit(this._client, this._push, this._accounts)
    : super(const AccountState());

  final SupabaseClient _client;
  final PushRepository _push;
  final AccountsRepository _accounts;

  GoTrueClient get _auth => _client.auth;

  /// True when signed in with an email (not an anonymous visitor).
  bool get hasAccount {
    final user = _auth.currentUser;
    return user != null && !user.isAnonymous;
  }

  String? get currentEmail => _auth.currentUser?.email;

  Future<void> signIn(String email, String password) async {
    if (email.trim().isEmpty || password.isEmpty) {
      emit(const AccountState(error: AccountFailure.credentialsRequired()));
      return;
    }
    emit(const AccountState(busy: true));
    try {
      await _auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      emit(const AccountState(done: true));
    } on AuthException catch (e) {
      emit(AccountState(error: AccountFailure.auth(e.code, e.message)));
    }
  }

  /// Back to a fresh anonymous session so the app keeps working. This
  /// device stops receiving the account's notifications first, while the
  /// account may still remove its subscription.
  Future<void> signOut() async {
    emit(const AccountState(busy: true));
    try {
      final endpoint = await DevicePush.disable();
      if (endpoint != null) await _push.remove(endpoint);
    } on Object catch (_) {
      // No Web Push here, or already gone: nothing to stop.
    }
    try {
      await _auth.signOut();
      await ensureSession(_client);
      emit(const AccountState(done: true));
    } on AuthException catch (e) {
      emit(AccountState(error: AccountFailure.auth(e.code, e.message)));
    }
  }

  /// Deletes the account and everything in it (N.209), then starts a fresh
  /// anonymous session. Its device subscriptions go with the account; this
  /// device only stops listening.
  Future<void> deleteAccount() async {
    emit(const AccountState(busy: true));
    try {
      await _accounts.deleteMyAccount();
    } on PostgrestException catch (e) {
      emit(
        AccountState(
          error: e.code == onlyAdminCannotLeave
              ? const AccountFailure.onlyAdmin()
              : const AccountFailure.deleteFailed(),
        ),
      );
      return;
    } on Object catch (_) {
      emit(const AccountState(error: AccountFailure.deleteFailed()));
      return;
    }
    try {
      await DevicePush.disable();
    } on Object catch (_) {
      // No Web Push here: nothing to stop.
    }
    try {
      // Local only: the account no longer exists on the server.
      await _auth.signOut(scope: SignOutScope.local);
    } on AuthException catch (_) {
      // Gone already: the fresh session below replaces it.
    }
    try {
      await ensureSession(_client);
    } on Object catch (_) {
      // The app starts a session again on its next request.
    }
    emit(const AccountState(done: true, deleted: true));
  }
}
