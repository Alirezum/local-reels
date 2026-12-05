import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/core/format.dart';

void main() {
  group('formatWatchDuration', () {
    test('formats seconds, minutes, and hours', () {
      expect(formatWatchDuration(0), '0s');
      expect(formatWatchDuration(999), '1s');
      expect(formatWatchDuration(48000), '48s');
      expect(formatWatchDuration(61000), '1m 1s');
      expect(formatWatchDuration(3599000), '59m 59s');
      expect(formatWatchDuration(3661000), '1h 1m 1s');
    });

    test('clamps negative values', () {
      expect(formatWatchDuration(-5000), '0s');
    });
  });

  group('watchMinutes', () {
    test('converts and rounds minutes', () {
      expect(watchMinutes(60000), 1.0);
      expect(watchMinutes(30000), 0.5);
      expect(watchMinutes(61000, decimals: 2), 1.02);
    });
  });

  group('formatClock', () {
    test('formats playback positions', () {
      expect(formatClock(const Duration(seconds: 65)), '1:05');
      expect(
        formatClock(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });
  });
}
