import 'package:equatable/equatable.dart';

/// A real (not anonymous) account, as admins see it.
class const Account({
  required final String id,
  required final String email,
  required final DateTime createdAt,
  required final bool isAdmin,

  /// The signed-in account itself.
  final bool isMe = false,
  final DateTime? lastSignInAt,
}) extends Equatable {
  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: json['user_id'] as String,
    email: json['email'] as String? ?? '',
    createdAt: DateTime.parse(json['created_at'] as String),
    lastSignInAt: json['last_sign_in_at'] == null
        ? null
        : DateTime.parse(json['last_sign_in_at'] as String),
    isAdmin: json['is_admin'] as bool? ?? false,
    isMe: json['is_me'] as bool? ?? false,
  );

  @override
  List<Object?> get props => [
    id,
    email,
    createdAt,
    lastSignInAt,
    isAdmin,
    isMe,
  ];
}

/// A link that makes one account.
class const Invite({
  required final String code,
  required final DateTime createdAt,
  required final DateTime expiresAt,
  final String? note,
  final DateTime? usedAt,
  final String? usedBy,
}) extends Equatable {
  factory Invite.fromJson(Map<String, dynamic> json) => Invite(
    code: json['code'] as String,
    note: json['note'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    expiresAt: DateTime.parse(json['expires_at'] as String),
    usedAt: json['used_at'] == null
        ? null
        : DateTime.parse(json['used_at'] as String),
    usedBy: json['used_by'] as String?,
  );

  @override
  List<Object?> get props => [code, note, createdAt, expiresAt, usedAt, usedBy];
}

/// What an invite page finds for its code.
enum InviteStatus { ok, used, expired, unknown }

abstract interface class AccountsRepository {
  /// Whether the signed-in account may manage accounts.
  Future<bool> isAdmin();

  Future<List<Account>> accounts();

  /// Newest first.
  Future<List<Invite>> invites();

  /// A new invite's code.
  Future<String> createInvite(String? note);

  /// Cancels an unused invite, or forgets a used or expired one.
  Future<void> deleteInvite(String code);

  Future<void> setAdmin(String userId, {required bool admin});

  Future<void> removeAccount(String userId);

  /// Deletes the signed-in account and everything in it (N.209). The only
  /// admin left is refused: the error's code is [onlyAdminCannotLeave].
  Future<void> deleteMyAccount();

  Future<InviteStatus> inviteStatus(String code);

  /// Makes the account and signs in with it. An email that already has an
  /// account uses the invite up: the error's code is
  /// [inviteUsedByExistingEmail].
  Future<void> redeemInvite(String code, String email, String password);
}

/// The error code of a redeem whose email already had an account: the
/// invite is used up (N.153).
const inviteUsedByExistingEmail = 'invite_used_email_exists';

/// The database's code for the only admin left deleting their account.
const onlyAdminCannotLeave = '22023';
