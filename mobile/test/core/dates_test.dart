import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/core/dates.dart';

void main() {
  test('formats a local date with zero padding', () {
    expect(localDateKey(DateTime(2026, 1, 2, 23, 59)), '2026-01-02');
    expect(localDateKey(DateTime(2026, 12, 5, 0, 0)), '2026-12-05');
  });

  test('uses the local calendar day across midnight', () {
    final before = DateTime(2026, 12, 5, 23, 59, 59);
    final after = DateTime(2026, 12, 6, 0, 0, 0);
    expect(localDateKey(before), '2026-12-05');
    expect(localDateKey(after), '2026-12-06');
  });

  test('pads years to four digits', () {
    expect(localDateKey(DateTime(42, 3, 4)), '0042-03-04');
  });
}
