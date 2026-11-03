import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/features/auth/domain/phone_number.dart';

void main() {
  test('a Zimbabwean number starting with 0 gets +263', () {
    expect(normalisePhoneNumber('0771234567'), '+263771234567');
    expect(normalisePhoneNumber('077 123 4567'), '+263771234567');
    expect(normalisePhoneNumber('(077) 123-4567'), '+263771234567');
  });

  test('263 and 00263 and + forms are accepted', () {
    expect(normalisePhoneNumber('263771234567'), '+263771234567');
    expect(normalisePhoneNumber('00263771234567'), '+263771234567');
    expect(normalisePhoneNumber('+263 77 123 4567'), '+263771234567');
  });

  test('other countries need the + and country code', () {
    expect(normalisePhoneNumber('+27821234567'), '+27821234567');
    expect(normalisePhoneNumber('27821234567'), isNull);
  });

  test('things that are not numbers are refused', () {
    expect(normalisePhoneNumber(''), isNull);
    expect(normalisePhoneNumber('   '), isNull);
    expect(normalisePhoneNumber('abc'), isNull);
    expect(normalisePhoneNumber('077'), isNull);
    expect(normalisePhoneNumber('+0771234567'), isNull);
    expect(normalisePhoneNumber('+2637712345678901234'), isNull);
  });
}
