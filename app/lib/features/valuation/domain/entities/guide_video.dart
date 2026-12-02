import 'package:equatable/equatable.dart';

/// A maintenance guide's video for a bike's model (`model_videos`, N.164):
/// chosen each week from YouTube by the collector's rules, in [language]
/// ('pt' or 'en'). [guide] is a `MaintenanceGuide`'s name.
class const GuideVideo({
  required final String guide,
  required final String language,
  required final String videoId,
  required final String title,
  final String? channel,
  final int? durationSeconds,
}) extends Equatable {
  @override
  List<Object?> get props => [
    guide,
    language,
    videoId,
    title,
    channel,
    durationSeconds,
  ];
}
