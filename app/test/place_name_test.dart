import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/formatting/place_name.dart';

void main() {
  test('connecting words in lower case inside the name', () {
    expect(placeName('Queluz E Belas'), 'Queluz e Belas');
    expect(placeName('Albufeira E Olhos De Água'), 'Albufeira e Olhos de Água');
    expect(placeName('Vila Nova De Gaia'), 'Vila Nova de Gaia');
    expect(placeName('Póvoa Do Varzim, Porto'), 'Póvoa do Varzim, Porto');
    expect(
      placeName('Santa Maria Da Feira, Travanca, Sanfins E Espargo'),
      'Santa Maria da Feira, Travanca, Sanfins e Espargo',
    );
  });

  test('the first and last words keep their capital', () {
    expect(placeName('A Dos Cunhados'), 'A dos Cunhados');
    expect(placeName('Lisboa'), 'Lisboa');
  });

  test('as written otherwise; blank is no place', () {
    expect(
      placeName('Matosinhos e Leça da Palmeira'),
      'Matosinhos e Leça da Palmeira',
    );
    expect(placeName('  Lisboa '), 'Lisboa');
    expect(placeName(''), isNull);
    expect(placeName(null), isNull);
  });
}
