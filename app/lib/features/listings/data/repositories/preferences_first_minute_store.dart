import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/first_minute_store.dart';

/// [FirstMinuteStore] on the device: one flag per account, never sent.
class PreferencesFirstMinuteStore(final SharedPreferences _preferences)
    implements FirstMinuteStore {
  static String _key(String? userId) => 'first_minute:${userId ?? 'device'}';

  @override
  bool isSettled(String? userId) => _preferences.getBool(_key(userId)) ?? false;

  @override
  Future<void> settle(String? userId) async {
    await _preferences.setBool(_key(userId), true);
  }
}
