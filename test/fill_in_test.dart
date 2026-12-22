import 'package:assentry/screens/profile/value_input.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what is typed on the ring screen saves as Profile would save it', () {
    expect(parseTyped('phone', '+44 7911 123456'), '+447911123456');
    expect(parseTyped('integer', ' 12 '), 12);
    expect(parseTyped('decimal', '2.5'), 2.5);
    expect(parseTyped('text', '  Product designer '), 'Product designer');
    expect(parseTyped('phone', '   '), isNull);
    // Profile keeps what was typed when it isn't a real number.
    expect(parseTyped('phone', 'call me'), 'call me');
    expect(keyboardFor('phone'), TextInputType.phone);
    expect(addressParts.first.$1, 'street_address');
  });

  test('a phone number is typed after its country code, flag and all', () {
    expect(dialCode('GB'), '44');
    expect(dialCode('NG'), '234');
    expect(dialCode('XX'), isNull);
    expect(parsePhone('07911 123456', 'GB'), '+447911123456');
    expect(parsePhone('7911 123456', 'GB'), '+447911123456');
    expect(parsePhone('0803 123 4567', 'NG'), '+2348031234567');
    // A number typed with its own + keeps its own country.
    expect(parsePhone('+1 415 555 2671', 'GB'), '+14155552671');
    expect(parsePhone('123', 'GB'), isNull);
    expect(parsePhone('  ', 'GB'), isNull);
  });
}
