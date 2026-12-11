import 'dart:async';

import 'package:flutter/foundation.dart';

import '../platform/app_build.dart';
import '../platform/user_agent.dart';
import 'app_error_report.dart';

/// Sends one report (`record_app_error`); a failure is ignored.
typedef AppErrorSend = Future<void> Function(AppErrorReport report);

/// Sends the app's uncaught errors to the database (N.234), so the admins
/// see them in "Estado da recolha" instead of only the person who met
/// them. Installed first thing in `main`, before Supabase is ready: errors
/// until then wait (at most [maxWaiting]) for [attach]. Each kind is sent
/// once a session and at most [maxPerSession] in all, so an error in a
/// frame that repeats doesn't flood the log; the database counts repeats
/// of a kind across sessions.
class ErrorReporter {
  ErrorReporter({String? platform})
    : platform =
          platform ??
          platformName(
            web: kIsWeb,
            os: defaultTargetPlatform.name,
            agent: kIsWeb ? userAgent : '',
          );

  /// The app's one reporter.
  static final instance = ErrorReporter();

  static const maxPerSession = 10;
  static const maxWaiting = 5;
  static const _maxMessage = 500;
  static const _maxStackLines = 30;

  /// [platformName]'s value for this device.
  final String platform;

  AppErrorSend? _send;
  String? Function()? _route;
  final _waiting = <AppErrorReport>[];
  final _seen = <String>{};

  /// Reports Flutter's errors (a widget's build, layout, a gesture) and the
  /// ones nothing caught (a future's), after what handled them before.
  /// The errors Flutter marks silent (an image that didn't load) are left
  /// out.
  void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      if (!details.silent) report(details.exception, details.stack);
    };
    final dispatcher = PlatformDispatcher.instance;
    final previousUncaught = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      report(error, stack);
      return previousUncaught?.call(error, stack) ?? false;
    };
  }

  /// Starts sending, with the waiting reports first; [route] gives the
  /// page on screen.
  void attach(AppErrorSend send, {String? Function()? route}) {
    _send = send;
    _route = route;
    final waiting = [..._waiting];
    _waiting.clear();
    waiting.forEach(_deliver);
  }

  /// Sends [error] unless its kind was sent already this session or the
  /// session's allowance is spent.
  void report(Object error, StackTrace? stack) {
    final message = _clip('$error'.trim(), _maxMessage);
    if (message.isEmpty || _seen.length >= maxPerSession) return;
    if (!_seen.add('${error.runtimeType}\n$message')) return;
    String? route;
    try {
      route = _route?.call();
    } on Object {
      route = null;
    }
    final lines = '${stack ?? ''}'.trimRight().split('\n');
    final text = lines.take(_maxStackLines).join('\n');
    final report = AppErrorReport(
      message: message,
      stack: text.isEmpty ? null : text,
      route: route,
      platform: platform,
      build: AppBuild.number.isEmpty ? null : AppBuild.number,
    );
    if (_send == null) {
      if (_waiting.length < maxWaiting) _waiting.add(report);
      return;
    }
    _deliver(report);
  }

  void _deliver(AppErrorReport report) {
    final send = _send;
    if (send == null) return;
    // Reporting must never raise another error to report.
    unawaited(() async {
      try {
        await send(report);
      } on Object catch (e) {
        debugPrint('Could not report the error: $e');
      }
    }());
  }

  static String _clip(String text, int max) =>
      text.length <= max ? text : text.substring(0, max);
}
