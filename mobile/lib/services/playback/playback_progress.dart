import 'package:flutter/foundation.dart';

/// Playback state published by the active media page.
///
/// A [null] value means the active item has no meaningful transport: photos,
/// failed videos, and videos with an unknown duration.
@immutable
class PlaybackProgress {
  const PlaybackProgress({
    required this.position,
    required this.duration,
    required this.playing,
  });

  final Duration position;
  final Duration duration;
  final bool playing;

  /// Position clamped into the current duration.
  Duration get clampedPosition {
    final total = duration.inMilliseconds;
    if (total <= 0) {
      return Duration.zero;
    }
    final current = position.inMilliseconds.clamp(0, total);
    return Duration(milliseconds: current);
  }

  /// Filled fraction from 0 to 1, safe for zero/negative durations.
  double get fraction {
    final total = duration.inMilliseconds;
    if (total <= 0) {
      return 0;
    }
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  String get currentLabel => formatPlaybackTime(clampedPosition);

  String get totalLabel => formatPlaybackTime(duration);

  @override
  bool operator ==(Object other) {
    return other is PlaybackProgress &&
        other.position == position &&
        other.duration == duration &&
        other.playing == playing;
  }

  @override
  int get hashCode => Object.hash(position, duration, playing);
}

/// Formats a transport clock the same way as the web client.
///
/// Invalid or negative values render `--:--`, values under an hour render
/// `m:ss`, and values of an hour or more render `h:mm:ss`.
String formatPlaybackTime(Duration? value) {
  if (value == null || value.isNegative) {
    return '--:--';
  }
  final total = value.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  }
  return '$minutes:$seconds';
}
