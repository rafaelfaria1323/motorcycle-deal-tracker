import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/auth/account_cubit.dart';
import 'package:motorcycle_deal_tracker/core/auth/account_text.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/accounts_repository.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/push_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Accounts implements AccountsRepository {
  _Accounts(this.failure);

  final Exception failure;
  int deletions = 0;

  @override
  Future<void> deleteMyAccount() async {
    deletions++;
    throw failure;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _Push implements PushRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

AccountCubit _cubit(AccountsRepository accounts) => AccountCubit(
  SupabaseClient(
    'https://db.example',
    'sb_publishable_test',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
  _Push(),
  accounts,
);

void main() {
  // N.209: a refused deletion keeps the account signed in and says why.
  test('the only admin left is told to name another admin', () async {
    final accounts = _Accounts(
      const PostgrestException(
        message: 'The only admin cannot delete their account',
        code: onlyAdminCannotLeave,
      ),
    );
    final cubit = _cubit(accounts);
    await cubit.deleteAccount();
    expect(accounts.deletions, 1);
    expect(cubit.state, const AccountState(error: AccountFailure.onlyAdmin()));
    expect(
      authErrorText(cubit.state.error!.code, cubit.state.error!.message),
      contains('outra conta'),
    );
    await cubit.close();
  });

  test('any other failure asks to try again', () async {
    for (final failure in [
      const PostgrestException(message: 'Supabase Auth answered 500'),
      Exception('offline'),
    ]) {
      final cubit = _cubit(_Accounts(failure));
      await cubit.deleteAccount();
      expect(
        cubit.state,
        const AccountState(error: AccountFailure.deleteFailed()),
        reason: '$failure',
      );
      expect(
        authErrorText(
          cubit.state.error!.code,
          cubit.state.error!.message,
          language: AppLanguage.english,
        ),
        "The account couldn't be deleted. "
        'Check your connection and try again.',
      );
      await cubit.close();
    }
  });
}
