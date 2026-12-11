import 'package:equatable/equatable.dart';

/// A kind of uncaught error of the app (`app_errors_report`, N.234): the
/// latest message, stack, page, platform and build, how often it
/// happened, and when first and last.
class const AppError({
  required final String message,
  final String? stack,
  final String? route,
  final String? build,
  required final String platform,
  required final int times,
  required final DateTime firstSeenAt,
  required final DateTime lastSeenAt,
}) extends Equatable {
  factory AppError.fromJson(Map<String, dynamic> json) => AppError(
    message: json['message'] as String,
    stack: json['stack'] as String?,
    route: json['route'] as String?,
    build: json['app_build'] as String?,
    platform: json['platform'] as String,
    times: (json['times'] as num).toInt(),
    firstSeenAt: DateTime.parse(json['first_seen_at'] as String),
    lastSeenAt: DateTime.parse(json['last_seen_at'] as String),
  );

  @override
  List<Object?> get props => [
    message,
    stack,
    route,
    build,
    platform,
    times,
    firstSeenAt,
    lastSeenAt,
  ];
}
