import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/wearable/heart_rate_monitor.dart';
import 'package:kinetrax/core/wearable/heart_rate_parser.dart';

void main() {
  group('parseHeartRate', () {
    test('reads an 8-bit value', () {
      expect(parseHeartRate([0x00, 72]), 72);
    });

    test('reads a 16-bit little-endian value', () {
      // 0x0104 = 260.
      expect(parseHeartRate([0x01, 0x04, 0x01]), 260);
    });

    test('ignores extra flag bits and trailing fields', () {
      // Sensor contact + RR interval present, 8-bit value 150.
      expect(parseHeartRate([0x1E, 150, 0x10, 0x03]), 150);
    });

    test('rejects truncated packets', () {
      expect(parseHeartRate([]), isNull);
      expect(parseHeartRate([0x00]), isNull);
      expect(parseHeartRate([0x01, 0x40]), isNull); // 16-bit flag, one byte
    });
  });

  group('isPlausibleHeartRate', () {
    test('accepts normal values', () {
      expect(isPlausibleHeartRate(60), isTrue);
      expect(isPlausibleHeartRate(190), isTrue);
    });

    test('rejects no-contact zero, nulls and nonsense', () {
      expect(isPlausibleHeartRate(0), isFalse);
      expect(isPlausibleHeartRate(null), isFalse);
      expect(isPlausibleHeartRate(500), isFalse);
    });
  });

  group('hasHuaweiCompanyId', () {
    test('recognises Huawei\'s company id 0x027D (little endian)', () {
      expect(
        ReactiveBleHeartRateMonitor.hasHuaweiCompanyId([0x7D, 0x02, 0x01]),
        isTrue,
      );
    });

    test('rejects other makers, empty and truncated data', () {
      expect(
        ReactiveBleHeartRateMonitor.hasHuaweiCompanyId([0x4C, 0x00, 0x10]),
        isFalse,
      ); // Apple
      expect(ReactiveBleHeartRateMonitor.hasHuaweiCompanyId([]), isFalse);
      expect(ReactiveBleHeartRateMonitor.hasHuaweiCompanyId([0x7D]), isFalse);
    });
  });
}
