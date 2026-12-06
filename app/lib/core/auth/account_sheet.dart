import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/di/injection.dart';
import '../../app/theme/app_theme.dart';
import '../widgets/confirm_delete.dart';
import 'account_cubit.dart';
import 'account_text.dart';
import '../localization/localizations.dart';

Future<void> showAccountSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider(
      create: (_) => getIt<AccountCubit>(),
      child: const _AccountSheet(),
    ),
  );
}

class const _AccountSheet() extends StatefulWidget {
  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AccountCubit>();

    return BlocConsumer<AccountCubit, AccountState>(
      listenWhen: (a, b) => !a.done && b.done,
      listener: (context, state) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final deleted = context.strings.accountDeleted;
        Navigator.of(context).pop();
        if (state.deleted) {
          messenger?.showSnackBar(SnackBar(content: Text(deleted)));
        }
      },
      builder: (context, state) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: cubit.hasAccount
                  ? _signedIn(context, cubit, state)
                  : _signIn(context, cubit, state),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _signedIn(
    BuildContext context,
    AccountCubit cubit,
    AccountState s,
  ) {
    return [
      Text(
        context.strings.yourAccount,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        context.strings.signedInAs(currentEmail: cubit.currentEmail.toString()),
      ),
      const SizedBox(height: 16),
      if (s.error != null) _error(context, s.error!),
      OutlinedButton(
        onPressed: s.busy ? null : cubit.signOut,
        child: Text(context.strings.signOut),
      ),
      // Apart and quieter than signing out, in the error colour: it can't
      // be undone, and a sheet asks first (N.209).
      const SizedBox(height: 24),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          icon: const Icon(Icons.delete_forever_outlined),
          label: Text(context.strings.deleteAccount),
          onPressed: s.busy ? null : () => _confirmDeletion(context, cubit),
        ),
      ),
    ];
  }

  Future<void> _confirmDeletion(
    BuildContext context,
    AccountCubit cubit,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: context.strings.deleteAccountQuestion,
      message: context.strings.deleteAccountWarning,
      confirmLabel: context.strings.deleteAccount,
    );
    if (confirmed) await cubit.deleteAccount();
  }

  List<Widget> _signIn(
    BuildContext context,
    AccountCubit cubit,
    AccountState s,
  ) {
    return [
      Text(
        context.strings.signIn,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(context.strings.yourAccountKeepsYourSearchesAndAlertsIn),
      const SizedBox(height: 16),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.username],
        decoration: InputDecoration(
          labelText: context.strings.email,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: true,
        autofillHints: const [AutofillHints.password],
        decoration: InputDecoration(
          labelText: context.strings.password,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => cubit.signIn(_email.text, _password.text),
      ),
      const SizedBox(height: 12),
      if (s.error != null) _error(context, s.error!),
      FilledButton(
        onPressed: s.busy
            ? null
            : () => cubit.signIn(_email.text, _password.text),
        child: Text(
          s.busy ? context.strings.signingIn : context.strings.signInAction,
        ),
      ),
    ];
  }

  Widget _error(BuildContext context, AccountFailure failure) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      authErrorText(failure.code, failure.message, language: context.language),
      style: AppTheme.errorText(context),
    ),
  );
}
