import 'package:local_reels/core/clock.dart';

class FakeClock extends Clock {
  FakeClock(int startMs) : _nowMs = startMs;

  int _nowMs;

  int get nowMsValue => _nowMs;

  void advance(int ms) {
    _nowMs += ms;
  }

  void set(int ms) {
    _nowMs = ms;
  }

  @override
  DateTime now() => DateTime.fromMillisecondsSinceEpoch(_nowMs);

  @override
  int nowMs() => _nowMs;
}
