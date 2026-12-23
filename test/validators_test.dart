import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/validators.dart';

void main() {
  group('Validators', () {
    test('amount', () {
      expect(Validators.amount(''), isNotNull);
      expect(Validators.amount('abc'), isNotNull);
      expect(Validators.amount('-5'), isNotNull);
      expect(Validators.amount('0'), isNotNull);
      expect(Validators.amount('250.50'), isNull);
    });
    test('pin', () {
      expect(Validators.pin('123'), isNotNull);
      expect(Validators.pin('abcd'), isNotNull);
      expect(Validators.pin('1234'), isNull);
    });
    test('required', () {
      expect(Validators.required('', 'Name'), isNotNull);
      expect(Validators.required('Rent', 'Name'), isNull);
    });
  });
}
