/// Formats [time] as a local calendar date key (`YYYY-MM-DD`).
///
/// Daily batches are keyed by the viewer's local day, matching the web app.
String localDateKey(DateTime time) {
  final local = time.toLocal();
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
