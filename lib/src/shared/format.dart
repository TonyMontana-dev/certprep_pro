/// Formats [duration] compactly, e.g. `45s`, `3m 05s`, `2h 04m`.
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  String two(int n) => n.toString().padLeft(2, '0');
  if (hours > 0) return '${hours}h ${two(minutes)}m';
  if (minutes > 0) return '${minutes}m ${two(seconds)}s';
  return '${seconds}s';
}

/// Formats a fraction in [0, 1] as a whole percentage, or an en dash when
/// there is no value.
String formatPercent(double? fraction) =>
    fraction == null ? '–' : '${(fraction * 100).round()}%';
