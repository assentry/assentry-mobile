import 'package:assentry/screens/profile/value_input.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what is typed on the ring screen saves as Profile would save it', () {
    expect(parseTyped('phone', '+44 7700 900123'), '+447700900123');
    expect(parseTyped('integer', ' 12 '), 12);
    expect(parseTyped('decimal', '2.5'), 2.5);
    expect(parseTyped('text', '  Product designer '), 'Product designer');
    expect(parseTyped('phone', '   '), isNull);
    expect(keyboardFor('phone'), TextInputType.phone);
    expect(addressParts.first.$1, 'street_address');
  });
}
