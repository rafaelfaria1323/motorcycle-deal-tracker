import 'dart:convert';

import 'package:collector/collector.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _chainPt = VideoSearch(
  motorcycleId: 'm1',
  brand: 'Yamaha',
  model: 'MT-07',
  aliases: ['MT07'],
  guide: 'chain',
  language: 'pt',
);

const _chainEn = VideoSearch(
  motorcycleId: 'm1',
  brand: 'Yamaha',
  model: 'MT-07',
  guide: 'chain',
  language: 'en',
);

YouTubeVideo _video({
  String id = 'aaaaaaaaaaa',
  String title = 'Yamaha MT-07 chain clean and lube',
  int seconds = 600,
  int views = 10000,
  int likes = 200,
  bool embeddable = true,
  bool public = true,
  bool live = false,
}) => YouTubeVideo(
  id: id,
  title: title,
  channel: 'Garage',
  durationSeconds: seconds,
  views: views,
  likes: likes,
  embeddable: embeddable,
  public: public,
  live: live,
);

Map<String, Object?> _item({
  String id = 'aaaaaaaaaaa',
  String title = 'MT-07 chain',
  String duration = 'PT10M5S',
  String privacy = 'public',
  bool embeddable = true,
}) => {
  'id': id,
  'snippet': {
    'title': title,
    'channelTitle': 'Garage',
    'liveBroadcastContent': 'none',
  },
  'contentDetails': {'duration': duration},
  'statistics': {'viewCount': '1500', 'likeCount': '30'},
  'status': {'privacyStatus': privacy, 'embeddable': embeddable},
};

void main() {
  group('isoDurationSeconds', () {
    test('reads days, hours, minutes and seconds', () {
      expect(isoDurationSeconds('PT10M5S'), 605);
      expect(isoDurationSeconds('PT1H'), 3600);
      expect(isoDurationSeconds('P1DT1S'), 86401);
      expect(isoDurationSeconds('PT45S'), 45);
    });
    test('anything else is unknown', () {
      expect(isoDurationSeconds('P0D'), 0);
      expect(isoDurationSeconds('PT'), isNull);
      expect(isoDurationSeconds('10:05'), isNull);
    });
  });

  group('titleWords and namesModel', () {
    test('words without accents or punctuation', () {
      expect(titleWords('Mudar o ÓLEO da MT-07!'), [
        'mudar',
        'o',
        'oleo',
        'da',
        'mt',
        '07',
      ]);
    });
    test('the model however it is spaced', () {
      expect(namesModel(titleWords('MT-07 chain'), 'MT-07'), isTrue);
      expect(namesModel(titleWords('mt07 chain'), 'MT-07'), isTrue);
      expect(namesModel(titleWords('MT 07 chain'), 'MT-07'), isTrue);
      expect(namesModel(titleWords('CB 750 Hornet'), 'CB750 Hornet'), isTrue);
    });
    test('never inside a longer name', () {
      expect(namesModel(titleWords('Yamaha R125 oil'), 'R1'), isFalse);
      expect(namesModel(titleWords('MT-09 chain'), 'MT-07'), isFalse);
      expect(namesModel(titleWords('chain'), ''), isFalse);
    });
  });

  group('videoQuery', () {
    test('the model and the job in the language', () {
      expect(videoQuery(_chainPt), 'Yamaha MT-07 corrente limpar lubrificar');
      expect(videoQuery(_chainEn), 'Yamaha MT-07 chain clean lube adjust');
    });
    test('none for an unknown guide or language', () {
      expect(
        videoQuery(
          const VideoSearch(
            motorcycleId: 'm1',
            brand: 'Yamaha',
            model: 'MT-07',
            guide: 'wheelie',
            language: 'en',
          ),
        ),
        isNull,
      );
    });
    test('every guide has words in both languages', () {
      for (final guide in guideVideoWords.values) {
        expect(guide.keys.toSet(), {'pt', 'en'});
      }
    });
  });

  group('videoRefusal', () {
    test('keeps a public, embeddable video of the model and the job', () {
      expect(videoRefusal(_chainEn, _video()), isNull);
      expect(
        videoRefusal(_chainPt, _video(title: 'Limpar a corrente da MT07')),
        isNull,
      );
    });
    test('refuses what the rules leave out', () {
      expect(videoRefusal(_chainEn, _video(public: false)), isNotNull);
      expect(videoRefusal(_chainEn, _video(embeddable: false)), isNotNull);
      expect(videoRefusal(_chainEn, _video(live: true)), 'live');
      expect(videoRefusal(_chainEn, _video(seconds: 40)), 'too short');
      expect(videoRefusal(_chainEn, _video(seconds: 3 * 3600)), 'too long');
      expect(
        videoRefusal(_chainEn, _video(title: 'MT-09 chain clean')),
        'other model',
      );
      expect(
        videoRefusal(_chainEn, _video(title: 'MT-07 oil change')),
        'other job or language',
      );
    });
    test('a Portuguese search keeps only Portuguese titles', () {
      expect(videoRefusal(_chainPt, _video()), 'other job or language');
    });
  });

  group('the first run\'s picks (CB650R, 2026-12-02)', () {
    const cb = VideoSearch(
      motorcycleId: 'm2',
      brand: 'Honda',
      model: 'CB650R',
      guide: 'service',
      language: 'en',
    );
    VideoSearch job(String guide, String language) => VideoSearch(
      motorcycleId: 'm2',
      brand: 'Honda',
      model: 'CB650R',
      guide: guide,
      language: language,
    );

    test('Shorts are refused by their tags', () {
      expect(
        videoRefusal(
          cb,
          _video(
            title:
                '#cb650r #motul #service #oilchange #maintenance #asmr '
                '#viral #shorts',
          ),
        ),
        'a Short',
      );
      expect(
        videoRefusal(
          job('battery', 'pt'),
          _video(
            title:
                'SUPER DICA: ECONOMIZE A CARGA DA BATERIA DA SUA MOTO - '
                'FAÇA ISSO AGORA MESMO 🚀 #honda #cb650r #cbr',
          ),
        ),
        'a Short',
      );
      expect(
        videoRefusal(cb, _video(title: 'CB650R service #shorts')),
        'a Short',
      );
      expect(videoRefusal(cb, _video(seconds: 150)), 'too short');
    });

    test('faults, prices and restrictions are not guides', () {
      expect(
        videoRefusal(
          job('brakes', 'pt'),
          _video(
            title:
                'Problema crônico na #cb650R? Pastilha de freios '
                'danificada ? 🤦🏻‍♂️❌️ @Kf650-R',
          ),
        ),
        'not a guide',
      );
      expect(
        videoRefusal(
          job('service', 'pt'),
          _video(
            title:
                'REVISÃO DE 6.000 KM DA CB650R - fui pego de surpresa em '
                'relação ao valor 😳🤑',
          ),
        ),
        'not a guide',
      );
      expect(
        videoRefusal(
          job('airFilter', 'en'),
          _video(
            title:
                'Honda CB650R Air Filter/A2 or LAMS Restriction Removal '
                'TUTORIAL',
          ),
        ),
        'not a guide',
      );
    });

    test('the guides stay', () {
      for (final (guide, language, title) in [
        ('chain', 'pt', 'Ajuste de corrente ideal para Honda Cb650r'),
        ('chain', 'en', 'Chain Care & Adjustment / Guide / Honda CB650R'),
        (
          'oil',
          'pt',
          'Troca do Óleo e Filtro do Motor Honda CB 650R ( DETALHADO )',
        ),
        ('brakes', 'en', 'HONDA CB650R - Brake fluid change FRONT & REAR'),
        (
          'coolant',
          'en',
          'Honda CB650R CBR650R Changing Coolant, Repairing Oil Leak From '
              'Water Pump.',
        ),
      ]) {
        final search = job(guide, language);
        expect(
          videoRefusal(search, _video(title: title)),
          isNull,
          reason: title,
        );
      }
    });

    test('a how-to comes before a more viewed video', () {
      final picked = pickVideo(cb, [
        _video(title: 'CB650R 20,000 km service', views: 900000),
        _video(
          id: 'bbbbbbbbbbb',
          title: 'How to service a Honda CB650R',
          views: 2000,
        ),
      ]);
      expect(picked?.id, 'bbbbbbbbbbb');
      expect(isHowToVideo(_video(title: 'Como trocar o óleo')), isTrue);
      expect(isHowToVideo(_video(title: 'CB650R service')), isFalse);
    });
  });

  group('pickVideo', () {
    test('the most viewed and liked of those kept', () {
      final picked = pickVideo(_chainEn, [
        _video(views: 1000, likes: 10),
        _video(id: 'bbbbbbbbbbb', views: 100000, likes: 3000),
        _video(id: 'ccccccccccc', views: 900000, title: 'MT-07 review'),
      ]);
      expect(picked?.id, 'bbbbbbbbbbb');
    });
    test('none when nothing is kept', () {
      expect(pickVideo(_chainEn, [_video(seconds: 30)]), isNull);
      expect(pickVideo(_chainEn, const []), isNull);
    });
  });

  group('findVideos', () {
    test('stores each search\'s pick, also none', () async {
      final stored = <String, String?>{};
      final outcomes = await findVideos(
        [_chainEn, _chainPt],
        search: (query, language) async => ['aaaaaaaaaaa'],
        details: (ids) async => [_video()],
        store: (s, v) async => stored[s.language] = v?.id,
      );
      expect(stored, {'en': 'aaaaaaaaaaa', 'pt': null});
      expect(outcomes.map((o) => o.candidates), [1, 1]);
      expect(videosReport(outcomes), contains('none kept of 1'));
      expect(videosReport(outcomes), contains('watch?v=aaaaaaaaaaa'));
    });
    test('a refused key stops the step, the rest left', () async {
      var stored = 0;
      final outcomes = await findVideos(
        [_chainEn, _chainPt],
        search: (query, language) async =>
            throw const YouTubeFailure('HTTP 403', status: 403),
        details: (ids) async => const [],
        store: (s, v) async => stored++,
      );
      expect(outcomes, hasLength(1));
      expect(outcomes.single.error, 'HTTP 403');
      expect(stored, 0);
    });
    test('a failed request leaves that search only', () async {
      final outcomes = await findVideos(
        [_chainEn, _chainPt],
        search: (query, language) async => language == 'en'
            ? throw const YouTubeFailure('no answer in time')
            : <String>[],
        details: (ids) async => const [],
        store: (s, v) async {},
      );
      expect(outcomes.map((o) => o.error), ['no answer in time', null]);
    });
    test('the report says when nothing was due', () {
      expect(videosReport(const []), contains('No search due'));
    });
  });

  group('YouTubeClient', () {
    test('searches and reads videos with the key in a header', () async {
      final requests = <http.Request>[];
      final waits = <Duration>[];
      final api = YouTubeClient(
        apiKey: 'secret',
        wait: (d) async => waits.add(d),
        httpClient: MockClient((r) async {
          requests.add(r);
          return r.url.path.endsWith('/search')
              ? http.Response(
                  jsonEncode({
                    'items': [
                      {
                        'id': {'videoId': 'aaaaaaaaaaa'},
                      },
                      {
                        'id': {'channelId': 'x'},
                      },
                    ],
                  }),
                  200,
                )
              : http.Response(
                  jsonEncode({
                    'items': [
                      _item(),
                      {'id': 'bbbbbbbbbbb'},
                    ],
                  }),
                  200,
                );
        }),
      );
      final ids = await api.search('Yamaha MT-07 chain', language: 'pt');
      expect(ids, ['aaaaaaaaaaa']);
      final videos = await api.videos(ids);
      expect(videos, hasLength(1));
      final v = videos.single;
      expect(v.durationSeconds, 605);
      expect(v.views, 1500);
      expect(v.likes, 30);
      expect(v.public && v.embeddable && !v.live, isTrue);
      expect(api.requests, 2);
      expect(waits, [const Duration(seconds: 1)]);
      for (final r in requests) {
        expect(r.headers['X-Goog-Api-Key'], 'secret');
        expect(r.url.toString(), isNot(contains('secret')));
      }
      expect(requests.first.url.queryParameters['relevanceLanguage'], 'pt');
      expect(requests.first.url.queryParameters['regionCode'], 'PT');
      expect(requests.first.url.queryParameters['videoEmbeddable'], 'true');
    });

    test('no request for no ids', () async {
      final api = YouTubeClient(
        apiKey: 'k',
        httpClient: MockClient((_) async => fail('no request expected')),
      );
      expect(await api.videos(const []), isEmpty);
      expect(api.requests, 0);
    });

    test('refusals and failures', () async {
      for (final (status, stops) in [(403, true), (400, true), (500, false)]) {
        final api = YouTubeClient(
          apiKey: 'k',
          httpClient: MockClient((_) async => http.Response('{}', status)),
        );
        await expectLater(
          api.search('q', language: 'en'),
          throwsA(
            isA<YouTubeFailure>().having((e) => e.stopsRun, 'stopsRun', stops),
          ),
        );
      }
      final broken = YouTubeClient(
        apiKey: 'k',
        httpClient: MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(
        broken.search('q', language: 'en'),
        throwsA(isA<YouTubeFailure>()),
      );
      final dropped = YouTubeClient(
        apiKey: 'k',
        httpClient: MockClient(
          (_) async => throw http.ClientException('reset'),
        ),
      );
      await expectLater(
        dropped.search('q', language: 'en'),
        throwsA(isA<YouTubeFailure>()),
      );
    });

    test('a private or unembeddable video says so', () {
      final v = YouTubeVideo.fromItem(
        _item(privacy: 'unlisted', embeddable: false),
      )!;
      expect(v.public, isFalse);
      expect(v.embeddable, isFalse);
      expect(YouTubeVideo.fromItem(_item(title: ' ')), isNull);
    });
  });
}
