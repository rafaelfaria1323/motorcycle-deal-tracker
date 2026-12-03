/// Whether this device already asked an account (or the anonymous visitor)
/// the first minute's questions (N.194): answered or "Agora não", they are
/// not asked again.
abstract interface class FirstMinuteStore {
  bool isSettled(String? userId);

  Future<void> settle(String? userId);
}
