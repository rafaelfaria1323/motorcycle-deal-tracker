import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/localizations.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/domain/unmatched_title.dart';
import 'package:motorcycle_deal_tracker/features/collector_status/presentation/unmatched_title_text.dart';
import 'package:motorcycle_deal_tracker/features/listings/domain/entities/catalog_model.dart';

const _mt07 = CatalogModel(
  id: 'mt07',
  brand: 'Yamaha',
  model: 'MT-07',
  minYear: 2018,
  isTracked: true,
);
const _mt09 = CatalogModel(
  id: 'mt09',
  brand: 'Yamaha',
  model: 'MT-09',
  minYear: 2018,
  isTracked: true,
);
const _cb650r = CatalogModel(
  id: 'cb650r',
  brand: 'Honda',
  model: 'CB650R',
  minYear: 2019,
  isTracked: true,
  aliases: ['CB 650 R'],
);
const _catalog = [_mt07, _mt09, _cb650r];

UnmatchedTitle _title(String brand, String title, {int ads = 4}) =>
    UnmatchedTitle(brand: brand, title: title, ads: ads);

void main() {
  test('reads the row the database returns', () {
    expect(
      UnmatchedTitle.fromJson(const {
        'brand': 'Yamaha',
        'title': 'mt 7 abs',
        'ads': 3,
        'example': 'Yamaha MT 7 ABS',
      }),
      const UnmatchedTitle(
        brand: 'Yamaha',
        title: 'mt 7 abs',
        ads: 3,
        example: 'Yamaha MT 7 ABS',
      ),
    );
  });

  test('a misspelling is offered as the closest model\'s name', () {
    final s = closestModel(_title('Yamaha', 'mt 7 abs'), _catalog)!;
    expect(s.model, _mt07);
    expect(s.words, 'mt 7');
    expect(s.exact, isFalse);
    expect(closestModel(_title('YAMAHA', 'mt o9'), _catalog)!.model, _mt09);
  });

  test('a title that already spells the model is exact', () {
    final s = closestModel(_title('Honda', 'cb 650 r neo'), _catalog)!;
    expect(s.model, _cb650r);
    expect(s.exact, isTrue);
    // Without the closing letters, as the collector reads it.
    expect(
      closestModel(_title('Honda', 'cb650 2021'), _catalog)!.exact,
      isTrue,
    );
  });

  test('nothing far, of another brand or too short is offered', () {
    expect(closestModel(_title('Yamaha', 'tracer 7 gt'), _catalog), isNull);
    expect(closestModel(_title('Honda', 'mt 07'), _catalog), isNull);
    expect(closestModel(_title('Yamaha', 'm 7'), _catalog), isNull);
    expect(closestModel(_title('Yamaha', ''), _catalog), isNull);
  });

  test('edit distance', () {
    expect(editDistance('mt07', 'mt07'), 0);
    expect(editDistance('mt7', 'mt07'), 1);
    expect(editDistance('mt09', 'mt07'), 1);
    expect(editDistance('', 'abc'), 3);
    expect(editDistance('kitten', 'sitting'), 3);
  });

  test('the row\'s lines in both languages', () {
    final title = _title('Yamaha', 'mt 7 abs', ads: 12);
    final s = closestModel(title, _catalog);
    expect(unmatchedTitleLines(title, s), [
      '12 anúncios',
      'Parece a Yamaha MT-07',
    ]);
    expect(unmatchedTitleLines(title, s, language: .english), [
      '12 listings',
      'Looks like the Yamaha MT-07',
    ]);
    final exact = _title('Honda', 'cb 650 r', ads: 1);
    expect(unmatchedTitleLines(exact, closestModel(exact, _catalog)), [
      '1 anúncio',
      'Já se escreve como Honda CB650R: outra regra deixou-o de fora',
    ]);
    expect(unmatchedTitleLines(_title('Yamaha', 'xj6', ads: 2), null), [
      '2 anúncios',
    ]);
    expect(quotedWords('mt 7'), '«mt 7»');
    expect(quotedWords('mt 7', language: .english), '“mt 7”');
  });
}
