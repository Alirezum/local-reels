import '../../core/clock.dart';
import '../../data/watch/watch_event.dart';

/// Accrues watch time only while a video is actually playing and flushes an
/// append-only event at least every 5 seconds and on every stop boundary.
///
/// Time is accrued from wall-clock deltas, not tick counts, so timer jitter
/// does not distort totals.
class WatchTracker {
  WatchTracker({required this.clock, required this.onEvent});

  static const int flushIntervalMs = 5000;
  static const int maxEventMs = 3600000;

  final Clock clock;
  final Future<void> Function(WatchEvent event) onEvent;

  String? _assetId;
  int? _startedAt;
  int _lastTickAt = 0;
  int _lastFlushAt = 0;
  int _accruedMs = 0;
  bool _playing = false;

  bool get isTracking => _playing && _assetId != null;
  String? get assetId => _assetId;

  /// Starts accrual for [assetId]. A different asset flushes the old interval
  /// first. Starting the same asset while already playing is a no-op.
  Future<void> start(String assetId) async {
    if (_playing && _assetId == assetId) {
      return;
    }
    if (_assetId != null) {
      await pause();
    }
    final now = clock.nowMs();
    _assetId = assetId;
    _startedAt = now;
    _lastTickAt = now;
    _lastFlushAt = now;
    _accruedMs = 0;
    _playing = true;
  }

  /// Adds elapsed playing time and flushes on the 5-second cadence.
  Future<void> tick() async {
    if (!_playing) {
      return;
    }
    final now = clock.nowMs();
    _accrue(now);
    if (now - _lastFlushAt >= flushIntervalMs) {
      await flush();
    }
  }

  /// Stops accrual and flushes the pending interval.
  Future<void> pause() async {
    if (!_playing) {
      return;
    }
    final now = clock.nowMs();
    _accrue(now);
    _playing = false;
    await flush();
  }

  /// Alias used by lifecycle and slide-change handlers.
  Future<void> stop() => pause();

  Future<void> flush() async {
    final now = clock.nowMs();
    final assetId = _assetId;
    if (assetId == null || _accruedMs <= 0) {
      _lastFlushAt = now;
      return;
    }
    final watchedMs = _accruedMs.clamp(0, maxEventMs);
    final startedAt = _startedAt ?? now;
    final endedAt = _lastTickAt < startedAt ? startedAt : _lastTickAt;
    final event = WatchEvent(
      assetId: assetId,
      startedAt: startedAt,
      endedAt: endedAt,
      watchedMs: watchedMs,
      recordedAt: now,
    );
    _accruedMs = 0;
    _startedAt = now;
    _lastFlushAt = now;
    await onEvent(event);
  }

  void _accrue(int now) {
    final delta = now - _lastTickAt;
    if (delta > 0) {
      _accruedMs += delta;
      _lastTickAt = now;
    }
  }
}
