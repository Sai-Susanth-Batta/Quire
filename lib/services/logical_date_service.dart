import 'package:intl/intl.dart';

/// Computes Quire's 4:00 AM logical day boundary and date formatting helpers.
class LogicalDateService {
  LogicalDateService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const int resetHour = 4;
  static final DateFormat _keyFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _headerFormat = DateFormat('EEEE, MMM d');
  static final DateFormat _shortDateFormat = DateFormat('MMM d');
  static final DateFormat _shortDateWithYearFormat = DateFormat('MMM d, yyyy');
  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final DateTime Function() _clock;

  DateTime now() => _clock();

  /// Returns the local calendar day (at midnight) representing the logical date
  /// for [dateTime], subtracting 4 hours so 00:00–03:59 belongs to the prior day.
  DateTime logicalDateFor(DateTime dateTime) {
    final local = dateTime.toLocal();
    final shifted = local.subtract(const Duration(hours: resetHour));
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  /// Formats a [DateTime] calendar day as `YYYY-MM-DD`.
  String formatKey(DateTime date) {
    return _keyFormat.format(DateTime(date.year, date.month, date.day));
  }

  /// Returns the active logical date key (`YYYY-MM-DD`) using the 4:00 AM rule.
  String activeLogicalDateKey([DateTime? instant]) {
    return formatKey(logicalDateFor(instant ?? _clock()));
  }

  /// Returns `true` if [value] strictly matches `YYYY-MM-DD`.
  bool isValidKey(String value) => _dateKeyPattern.hasMatch(value);

  /// Parses a `YYYY-MM-DD` logical date key into a local midnight [DateTime].
  DateTime parseKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid logical date key: $key');
    }
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    return DateTime(year, month, day);
  }

  /// Returns `true` when local wall-clock time is between 00:00 and 03:59:59,
  /// meaning the logical date still points to the previous calendar day.
  bool isBeforeResetWindow([DateTime? instant]) {
    final local = (instant ?? _clock()).toLocal();
    return local.hour < resetHour;
  }

  /// Computes the duration until the next 4:00 AM local rollover boundary.
  Duration durationUntilNextRollover([DateTime? instant]) {
    final local = (instant ?? _clock()).toLocal();
    var nextReset = DateTime(local.year, local.month, local.day, resetHour);
    if (!nextReset.isAfter(local)) {
      nextReset = nextReset.add(const Duration(days: 1));
    }
    final diff = nextReset.difference(local);
    return diff.isNegative ? const Duration(seconds: 1) : diff;
  }

  /// Friendly header date label, e.g. `Sunday, Dec 20`.
  String formatHeaderLabel(String dateKey) {
    return _headerFormat.format(parseKey(dateKey));
  }

  /// Concise relative label for past/future dates relative to [activeDateKey].
  String formatRelativeDate(String dateKey, String activeDateKey) {
    final date = parseKey(dateKey);
    final active = parseKey(activeDateKey);
    final delta = active.difference(date).inDays;
    if (delta == 0) return 'Today';
    if (delta == 1) return 'Yesterday';
    if (delta == -1) return 'Tomorrow';
    if (date.year == active.year) {
      return _shortDateFormat.format(date);
    }
    return _shortDateWithYearFormat.format(date);
  }
}
