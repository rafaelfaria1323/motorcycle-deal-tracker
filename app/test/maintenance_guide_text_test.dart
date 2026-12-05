import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/app/router/app_routes.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/valuation/domain/entities/guide_video.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_guide_text.dart';
import 'package:motorcycle_deal_tracker/features/valuation/presentation/maintenance_text.dart';

void main() {
  group('guideText', () {
    test('every guide has its text and steps in both languages', () {
      for (final language in AppLanguage.values) {
        final titles = <String>{};
        for (final guide in MaintenanceGuide.values) {
          final text = guideText(guide, language: language);
          expect(text.title, isNotEmpty, reason: '$guide');
          expect(text.when, isNotEmpty, reason: '$guide');
          expect(text.tools, isNotEmpty, reason: '$guide');
          expect(text.caution, isNotEmpty, reason: '$guide');
          expect(text.steps.length, greaterThanOrEqualTo(3), reason: '$guide');
          titles.add(text.title);
        }
        expect(titles, hasLength(MaintenanceGuide.values.length));
      }
    });

    test('steps are the lines, trimmed, in the same number per language', () {
      for (final guide in MaintenanceGuide.values) {
        final pt = guideText(guide).steps;
        final en = guideText(guide, language: .english).steps;
        expect(pt.length, en.length, reason: '$guide');
        expect(pt.every((s) => s == s.trim() && s.isNotEmpty), isTrue);
      }
      expect(guideText(.oil).steps.first, startsWith('Para ver o nível'));
    });

    test('speaks of the manual for the figures', () {
      for (final guide in [
        MaintenanceGuide.chain,
        MaintenanceGuide.oil,
        MaintenanceGuide.tyres,
      ]) {
        expect(guideText(guide).steps.join(' '), contains('manual'));
      }
    });
  });

  test('guideFor: a due service or valve check opens its guide', () {
    expect(guideFor(MaintenanceKind.service), MaintenanceGuide.service);
    expect(guideFor(MaintenanceKind.valveCheck), MaintenanceGuide.valves);
    expect(guideFor(MaintenanceKind.brakeFluid), MaintenanceGuide.brakes);
    expect(guideFor(MaintenanceKind.tyres), MaintenanceGuide.tyres);
    expect(guideFor(MaintenanceKind.chain), MaintenanceGuide.chain);
  });

  test('guideNamed: by the name in the link, null for any other', () {
    expect(guideNamed('airFilter'), MaintenanceGuide.airFilter);
    expect(guideNamed('oil'), MaintenanceGuide.oil);
    expect(guideNamed('pistons'), isNull);
    expect(guideNamed(null), isNull);
  });

  group('videoSearchUrl', () {
    test('searches YouTube for the bike and the job, in the language', () {
      final url = videoSearchUrl(.oil, bike: 'Yamaha MT-07');
      expect(url.scheme, 'https');
      expect(url.host, 'www.youtube.com');
      expect(url.path, '/results');
      expect(
        url.queryParameters['search_query'],
        'Yamaha MT-07 mudar óleo e filtro',
      );
      expect(
        videoSearchUrl(
          .chain,
          bike: 'Honda CB650R',
          language: .english,
        ).queryParameters['search_query'],
        'Honda CB650R chain clean lube adjust',
      );
    });

    test('any motorcycle without a bike, or with a blank one', () {
      expect(
        videoSearchUrl(.tyres).queryParameters['search_query'],
        'mota verificar pressão e desgaste pneus',
      );
      expect(
        videoSearchUrl(
          .valves,
          bike: ' ',
          language: .english,
        ).queryParameters['search_query'],
        'motorcycle valve clearance check',
      );
    });

    test('every guide has its own search words', () {
      for (final language in AppLanguage.values) {
        final searches = {
          for (final guide in MaintenanceGuide.values)
            videoSearchUrl(guide, language: language).toString(),
        };
        expect(searches, hasLength(MaintenanceGuide.values.length));
      }
    });
  });

  test('links: a guide for a bike, the list for one or for any', () {
    expect(AppRoutes.maintenanceGuides(), '/maintenance');
    expect(
      AppRoutes.maintenanceGuides(bike: 'Yamaha MT-07'),
      '/maintenance?bike=Yamaha+MT-07',
    );
    final link = Uri.parse(
      AppRoutes.maintenanceGuide('oil', bike: 'Honda CB650R & Co'),
    );
    expect(link.path, '/maintenance-guide');
    expect(link.queryParameters, {'guide': 'oil', 'bike': 'Honda CB650R & Co'});
    expect(
      AppRoutes.maintenanceGuide('chain'),
      '/maintenance-guide?guide=chain',
    );
    // The account's bike, for its manual's figures (N.163).
    expect(
      Uri.parse(
        AppRoutes.maintenanceGuide('chain', bike: 'Yamaha R7', owned: 'b1'),
      ).queryParameters,
      {'guide': 'chain', 'bike': 'Yamaha R7', 'owned': 'b1'},
    );
    expect(AppRoutes.maintenanceGuides(owned: 'b1'), '/maintenance?owned=b1');
  });

  group('guide videos (N.164)', () {
    const oilPt = GuideVideo(
      guide: 'oil',
      language: 'pt',
      videoId: 'aaaaaaaaaaa',
      title: 'Mudar o óleo da MT-07',
      channel: 'Garagem',
      durationSeconds: 725,
    );
    const oilEn = GuideVideo(
      guide: 'oil',
      language: 'en',
      videoId: 'bbbbbbbbbbb',
      title: 'MT-07 oil change',
    );
    const chainEn = GuideVideo(
      guide: 'chain',
      language: 'en',
      videoId: 'ccccccccccc',
      title: 'MT-07 chain',
    );

    test("the guide's video in the app's language, else the other", () {
      const all = [oilEn, oilPt, chainEn];
      expect(guideVideo(all, .oil), oilPt);
      expect(guideVideo(all, .oil, language: .english), oilEn);
      expect(guideVideo(all, .chain), chainEn);
      expect(guideVideo(all, .brakes), isNull);
      expect(guideVideo(const [], .oil), isNull);
    });

    test("YouTube's addresses for the video", () {
      expect(
        videoWatchUrl('aaaaaaaaaaa').toString(),
        'https://www.youtube.com/watch?v=aaaaaaaaaaa',
      );
      expect(
        videoThumbnailUrl('aaaaaaaaaaa').toString(),
        'https://i.ytimg.com/vi/aaaaaaaaaaa/hqdefault.jpg',
      );
      final embed = videoEmbedUrl('aaaaaaaaaaa');
      expect(embed.host, 'www.youtube-nocookie.com');
      expect(embed.path, '/embed/aaaaaaaaaaa');
      expect(embed.queryParameters, {
        'rel': '0',
        'playsinline': '1',
        'autoplay': '1',
      });
    });

    test('the length as YouTube writes it', () {
      expect(videoLength(oilPt), '12:05');
      expect(videoLength(oilEn), isNull);
      expect(
        videoLength(
          const GuideVideo(
            guide: 'service',
            language: 'en',
            videoId: 'ddddddddddd',
            title: 'Service',
            durationSeconds: 3725,
          ),
        ),
        '1:02:05',
      );
    });

    test('the channel, none when blank', () {
      expect(videoChannel(oilPt), 'Garagem');
      expect(videoChannel(oilEn), isNull);
      expect(
        videoChannel(
          const GuideVideo(
            guide: 'oil',
            language: 'pt',
            videoId: 'eeeeeeeeeee',
            title: 'Óleo',
            channel: ' ',
          ),
        ),
        isNull,
      );
    });

    test("the still's label names the video", () {
      expect(
        videoPlayLabel(oilPt),
        '${AppLanguage.portuguese.messages.guidePlayVideo}: '
        'Mudar o óleo da MT-07',
      );
      expect(
        videoPlayLabel(oilEn, language: .english),
        '${AppLanguage.english.messages.guidePlayVideo}: MT-07 oil change',
      );
    });
  });
}
