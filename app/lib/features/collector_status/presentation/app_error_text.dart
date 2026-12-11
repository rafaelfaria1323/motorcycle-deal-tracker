import '../../../core/formatting/formatters.dart';
import '../../../core/localization/localizations.dart';
import '../../listings/presentation/listing_card_text.dart';
import '../domain/app_error.dart';

/// Seen in the last 24 hours: the row's icon takes the error colour.
bool isRecentAppError(AppError error, {DateTime? now}) =>
    (now ?? DateTime.now()).difference(error.lastSeenAt) <
    const Duration(days: 1);

/// The row's lines under the message (N.234): how often and when last
/// ("5 vezes · há 2 h"), then where ("web Chrome, versão 812 · /deals/:id").
List<String> appErrorLines(
  AppError error, {
  DateTime? now,
  AppLanguage language = .portuguese,
}) {
  final messages = language.messages;
  return [
    '${messages.appErrorTimes(count: error.times)} · '
        '${listingAgeText(error.lastSeenAt, now: now, language: language)}',
    [
      [
        error.platform,
        if (error.build case final b?) messages.appErrorBuild(build: b),
      ].join(', '),
      ?error.route,
    ].join(' · '),
  ];
}

/// Everything about the error, to read in the sheet and copy: the message,
/// where, when first seen, then the stack.
String appErrorDetails(
  AppError error, {
  DateTime? now,
  AppLanguage language = .portuguese,
}) {
  final first = error.firstSeenAt;
  return [
    error.message,
    '',
    ...appErrorLines(error, now: now, language: language),
    language.messages.appErrorFirstSeen(
      date: '${Formatters.date(first)} ${Formatters.time(first)}',
    ),
    if (error.stack case final stack?) ...['', stack],
  ].join('\n');
}
