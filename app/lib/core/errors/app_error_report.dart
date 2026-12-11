import 'package:equatable/equatable.dart';

/// An uncaught error as the app sends it to `record_app_error` (N.234).
/// The database cleans the texts again (phone numbers, e-mails, tokens) and
/// keeps no account.
class const AppErrorReport({
  required final String message,
  final String? stack,

  /// The page's path ("/deals/…"); the database replaces ids with ":id".
  final String? route,

  /// "web Chrome", "android"... ([platformName]).
  required final String platform,

  /// The deploy's run number, when the build was given one.
  final String? build,
}) extends Equatable {
  @override
  List<Object?> get props => [message, stack, route, platform, build];
}

/// The platform as the error log shows it: "android" in the app, "web"
/// and the browser's name in a browser ("web Safari"), from its user agent.
String platformName({
  required bool web,
  required String os,
  String agent = '',
}) {
  if (!web) return os;
  final browser = switch (agent) {
    _ when agent.contains('Edg') => 'Edge',
    _ when agent.contains('OPR/') => 'Opera',
    _ when agent.contains('SamsungBrowser/') => 'Samsung',
    _ when agent.contains('Firefox/') || agent.contains('FxiOS/') => 'Firefox',
    _ when agent.contains('Chrome/') || agent.contains('CriOS/') => 'Chrome',
    _ when agent.contains('Safari/') => 'Safari',
    _ => null,
  };
  return browser == null ? 'web' : 'web $browser';
}
