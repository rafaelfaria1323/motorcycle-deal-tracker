import '../../../core/localization/localizations.dart';
import '../domain/entities/guide_video.dart';
import '../domain/entities/maintenance_kind.dart';

/// The maintenance guides of "A minha mota" (N.162): written steps in the
/// app's languages and a YouTube search for videos of the job.
enum MaintenanceGuide {
  chain,
  oil,
  tyres,
  brakes,
  coolant,
  battery,
  airFilter,
  service,
  valves,
}

/// One guide's text, in [language].
typedef GuideText = ({
  String title,
  String when,
  String tools,
  List<String> steps,
  String caution,
});

GuideText guideText(
  MaintenanceGuide guide, {
  AppLanguage language = .portuguese,
}) {
  final s = language.messages;
  final (title, timing, tools, steps, caution) = switch (guide) {
    .chain => (
      s.guideChainTitle,
      s.guideChainWhen,
      s.guideChainTools,
      s.guideChainSteps,
      s.guideChainCaution,
    ),
    .oil => (
      s.guideOilTitle,
      s.guideOilWhen,
      s.guideOilTools,
      s.guideOilSteps,
      s.guideOilCaution,
    ),
    .tyres => (
      s.guideTyresTitle,
      s.guideTyresWhen,
      s.guideTyresTools,
      s.guideTyresSteps,
      s.guideTyresCaution,
    ),
    .brakes => (
      s.guideBrakesTitle,
      s.guideBrakesWhen,
      s.guideBrakesTools,
      s.guideBrakesSteps,
      s.guideBrakesCaution,
    ),
    .coolant => (
      s.guideCoolantTitle,
      s.guideCoolantWhen,
      s.guideCoolantTools,
      s.guideCoolantSteps,
      s.guideCoolantCaution,
    ),
    .battery => (
      s.guideBatteryTitle,
      s.guideBatteryWhen,
      s.guideBatteryTools,
      s.guideBatterySteps,
      s.guideBatteryCaution,
    ),
    .airFilter => (
      s.guideAirFilterTitle,
      s.guideAirFilterWhen,
      s.guideAirFilterTools,
      s.guideAirFilterSteps,
      s.guideAirFilterCaution,
    ),
    .service => (
      s.guideServiceTitle,
      s.guideServiceWhen,
      s.guideServiceTools,
      s.guideServiceSteps,
      s.guideServiceCaution,
    ),
    .valves => (
      s.guideValvesTitle,
      s.guideValvesWhen,
      s.guideValvesTools,
      s.guideValvesSteps,
      s.guideValvesCaution,
    ),
  };
  return (
    title: title,
    when: timing,
    tools: tools,
    steps: [
      for (final step in steps.split('\n'))
        if (step.trim().isNotEmpty) step.trim(),
    ],
    caution: caution,
  );
}

/// The guide of a due maintenance line ("Revisão aos 20 000 km").
MaintenanceGuide guideFor(MaintenanceKind kind) => switch (kind) {
  .service => .service,
  .valveCheck => .valves,
  .brakeFluid => .brakes,
  .tyres => .tyres,
  .chain => .chain,
};

/// The guide named in a link (`?guide=oil`); null for any other name.
MaintenanceGuide? guideNamed(String? name) {
  for (final guide in MaintenanceGuide.values) {
    if (guide.name == name) return guide;
  }
  return null;
}

/// A YouTube search for videos of [guide] on [bike] ("Yamaha MT-07 mudar
/// óleo e filtro"), or on any motorcycle without one, in [language]'s
/// words. A search, not chosen videos: no API, no key, and it finds what
/// is new; it opens outside the app.
Uri videoSearchUrl(
  MaintenanceGuide guide, {
  String? bike,
  AppLanguage language = .portuguese,
}) {
  final s = language.messages;
  final words = switch (guide) {
    .chain => s.guideChainSearch,
    .oil => s.guideOilSearch,
    .tyres => s.guideTyresSearch,
    .brakes => s.guideBrakesSearch,
    .coolant => s.guideCoolantSearch,
    .battery => s.guideBatterySearch,
    .airFilter => s.guideAirFilterSearch,
    .service => s.guideServiceSearch,
    .valves => s.guideValvesSearch,
  };
  final name = bike?.trim();
  final subject = name == null || name.isEmpty ? s.guideAnyBike : name;
  return Uri.https('www.youtube.com', '/results', {
    'search_query': '$subject $words',
  });
}

/// The video of [guide] among a bike's [videos] (N.164): the one in
/// [language] when there is one, else the other language's; null when
/// the weekly step found none.
GuideVideo? guideVideo(
  List<GuideVideo> videos,
  MaintenanceGuide guide, {
  AppLanguage language = .portuguese,
}) {
  final forGuide = [
    for (final v in videos)
      if (v.guide == guide.name) v,
  ];
  return forGuide.where((v) => v.language == language.code).firstOrNull ??
      forGuide.firstOrNull;
}

/// The video's page on YouTube.
Uri videoWatchUrl(String videoId) =>
    Uri.https('www.youtube.com', '/watch', {'v': videoId});

/// The video's still, from YouTube's image server.
Uri videoThumbnailUrl(String videoId) =>
    Uri.https('i.ytimg.com', '/vi/$videoId/hqdefault.jpg');

/// YouTube's embedded player for the video, without its cookies until it
/// plays (youtube-nocookie), starting at once (the tap chose it), with
/// only the same channel's videos at the end.
Uri videoEmbedUrl(String videoId) => Uri.https(
  'www.youtube-nocookie.com',
  '/embed/$videoId',
  {'rel': '0', 'playsinline': '1', 'autoplay': '1'},
);

/// A video's length as YouTube writes it on the still ("12:05",
/// "1:02:05"); null when unknown.
String? videoLength(GuideVideo video) {
  final seconds = video.durationSeconds;
  if (seconds == null || seconds <= 0) return null;
  return seconds >= 3600
      ? '${seconds ~/ 3600}:${_two(seconds % 3600 ~/ 60)}:${_two(seconds % 60)}'
      : '${seconds ~/ 60}:${_two(seconds % 60)}';
}

/// The video's channel, null when it has none or only spaces.
String? videoChannel(GuideVideo video) {
  final channel = video.channel?.trim() ?? '';
  return channel.isEmpty ? null : channel;
}

/// What a screen reader says for the video's still: the action and the
/// video's own title ("Ver o vídeo: Mudar o óleo da MT-07").
String videoPlayLabel(GuideVideo video, {AppLanguage language = .portuguese}) =>
    '${language.messages.guidePlayVideo}: ${video.title}';

String _two(int n) => n.toString().padLeft(2, '0');
