/// Formats a watch duration for the dashboard and feed subtitles.
///
/// Whole seconds are rounded only at display time; stored values stay in
/// milliseconds.
String formatWatchDuration(int milliseconds) {
  final totalSeconds = (milliseconds / 1000).round().clamp(0, 1 << 31).toInt();
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '${hours}h ${minutes}m ${seconds}s';
  }
  if (minutes > 0) {
    return '${minutes}m ${seconds}s';
  }
  return '${seconds}s';
}

/// Minutes for chart labels, rounded to [decimals] places.
double watchMinutes(int milliseconds, {int decimals = 1}) {
  var factor = 1;
  for (var i = 0; i < decimals; i++) {
    factor *= 10;
  }
  final minutes = milliseconds / 60000;
  return (minutes * factor).round() / factor;
}

/// A short clock label such as `1:05` or `1:02:03`.
String formatClock(Duration duration) {
  final total = duration.inSeconds.clamp(0, 1 << 31).toInt();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  }
  return '$minutes:$seconds';
}
