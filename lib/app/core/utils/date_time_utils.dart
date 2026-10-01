class DateTimeUtils {
  DateTimeUtils._();

  /// Formats a [DateTime] into a standard 12-hour time string (e.g., "10:30 AM", "04:05 PM").
  static String formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--:--';
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$formattedHour:$minute $period';
  }

  /// Formats a [DateTime] with seconds (e.g., "10:30:15 AM").
  static String formatTimeWithSeconds(DateTime? dateTime) {
    if (dateTime == null) return '--:--:--';
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final second = dateTime.second.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$formattedHour:$minute:$second $period';
  }

  /// Formats a [Duration] into digital stopwatch format (e.g., "04:12" or "01:23:45").
  static String formatDigitalClock(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  /// Formats a [Duration] into human-readable text (e.g., "14m 20s", "1h 10m", "45s").
  static String formatDurationReadable(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      if (minutes > 0) {
        return '${hours}h ${minutes}m';
      }
      return '${hours}h';
    }
    if (minutes > 0) {
      if (seconds > 0) {
        return '${minutes}m ${seconds}s';
      }
      return '${minutes}m';
    }
    return '${seconds}s';
  }

  /// Formats start and end times into a range string (e.g., "10:30 AM – 10:45 AM").
  static String formatTimeRange(DateTime? start, DateTime? end) {
    final startStr = formatTime(start);
    final endStr = formatTime(end);
    return '$startStr – $endStr';
  }
}
