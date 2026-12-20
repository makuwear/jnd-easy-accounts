import 'package:flutter_test/flutter_test.dart';
import 'package:jnd_eazy_accounts/core/utils/safe_cast.dart';

void main() {
  group('safe_cast PostgreSQL JSON resilience', () {
    test('toDouble handles strings, numbers, nulls, and NaN', () {
      expect(toDouble('12500'), 12500.0);
      expect(toDouble('0.000'), 0.0);
      expect(toDouble(' -45.75 '), -45.75);
      expect(toDouble(42), 42.0);
      expect(toDouble(null, 5.0), 5.0);
      expect(toDouble('NaN', 0.0), 0.0);
      expect(toDouble('not-a-number', 1.5), 1.5);
    });

    test('toInt and toIntOrNull handle numeric strings cleanly', () {
      expect(toInt('18'), 18);
      expect(toInt('18.9'), 18);
      expect(toIntOrNull(''), isNull);
      expect(toIntOrNull(null), isNull);
      expect(toIntOrNull('42'), 42);
    });

    test('toBool parses Laravel/SQLite boolean formats', () {
      expect(toBool(true), isTrue);
      expect(toBool(1), isTrue);
      expect(toBool('Yes'), isTrue);
      expect(toBool('false'), isFalse);
      expect(toBool(0), isFalse);
      expect(toBool(null), isFalse);
    });
  });
}
