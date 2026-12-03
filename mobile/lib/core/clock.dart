/// Injectable wall clock so playback and watch-tracking logic can be tested
/// without sleeping.
abstract class Clock {
  const Clock();

  DateTime now();

  int nowMs() => now().millisecondsSinceEpoch;
}

class SystemClock extends Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}
