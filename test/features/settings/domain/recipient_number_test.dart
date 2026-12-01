import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/features/settings/domain/validators/recipient_number.dart';

void main() {
  test('normalizes spaces, dashes and leading plus', () {
    expect(normalizeRecipientNumber('+20 10-1234 5678'), '201012345678');
  });

  test('normalizes leading 00', () {
    expect(normalizeRecipientNumber('00201012345678'), '201012345678');
  });

  test('accepts a valid international number', () {
    expect(validateRecipientNumber('201012345678'), isNull);
  });

  test('rejects empty input', () {
    expect(validateRecipientNumber(''), isNotNull);
  });

  test('rejects a local number starting with 0', () {
    expect(validateRecipientNumber('01012345678'), isNotNull);
  });

  test('rejects letters', () {
    expect(validateRecipientNumber('20abc'), isNotNull);
  });

  test('rejects too short and too long numbers', () {
    expect(validateRecipientNumber('201234'), isNotNull);
    expect(validateRecipientNumber('2012345678901234'), isNotNull);
  });
}
