import 'package:hive/hive.dart';
import '../models/models.dart';

/// Keeps one [DoseLog] per scheduled dose, so the home and history screens
/// have something to count.
class DoseService {
  static const _lastSyncKey = 'last_dose_sync';

  Box<Medicine> get _medicines => Hive.box<Medicine>('medicines');
  Box<DoseLog> get _logs => Hive.box<DoseLog>('dose_logs');
  Box get _settings => Hive.box('settings');

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime? scheduledAt(DateTime day, String time) {
    final parts = time.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  static String logId(String medicineId, DateTime scheduled) =>
      '$medicineId-${scheduled.toIso8601String()}';

  /// Creates today's doses, and marks unticked doses from earlier days missed.
  Future<void> sync({DateTime? now}) async {
    final today = _day(now ?? DateTime.now());

    // Days since the app was last opened, so skipped days count as missed.
    final last = _settings.get(_lastSyncKey) as DateTime?;
    var day = last == null || last.isAfter(today) ? today : _day(last);
    while (day.isBefore(today)) {
      await _createLogs(day);
      day = DateTime(day.year, day.month, day.day + 1);
    }

    await _removeStalePending(today);
    await _createLogs(today);

    for (final log in _logs.values.toList()) {
      if (log.status == 'pending' && log.scheduledTime.isBefore(today)) {
        log.status = 'missed';
        await log.save();
      }
    }
    await _settings.put(_lastSyncKey, today);
  }

  /// Ticks a dose as taken, or unticks it, and adjusts the stock count.
  Future<void> toggle(DoseLog log, {DateTime? now}) async {
    final taken = log.status != 'done';
    log
      ..status = taken ? 'done' : 'pending'
      ..takenTime = taken ? (now ?? DateTime.now()) : null;
    await log.save();

    for (final m in _medicines.values) {
      if (m.id != log.medicineId) continue;
      final stock = m.stockCount + (taken ? -1 : 1);
      m.stockCount = stock < 0 ? 0 : stock;
      await m.save();
      break;
    }
  }

  Iterable<DateTime> _dosesOn(Medicine m, DateTime day) {
    final start = m.startDate;
    final end = m.endDate;
    if (!m.isActive ||
        (start != null && day.isBefore(_day(start))) ||
        (end != null && day.isAfter(_day(end)))) {
      return const [];
    }
    return m.times.map((t) => scheduledAt(day, t)).whereType<DateTime>();
  }

  Future<void> _createLogs(DateTime day) async {
    for (final m in _medicines.values.toList()) {
      for (final at in _dosesOn(m, day)) {
        final id = logId(m.id, at);
        if (_logs.containsKey(id)) continue;
        await _logs.put(
          id,
          DoseLog(
            id: id,
            medicineId: m.id,
            medicineName: m.name,
            scheduledTime: at,
          ),
        );
      }
    }
  }

  /// Drops today's unticked doses that no longer match a schedule.
  Future<void> _removeStalePending(DateTime today) async {
    final valid = {
      for (final m in _medicines.values)
        for (final at in _dosesOn(m, today)) logId(m.id, at),
    };
    for (final log in _logs.values.toList()) {
      if (log.status == 'pending' &&
          !log.scheduledTime.isBefore(today) &&
          !valid.contains(log.id)) {
        await log.delete();
      }
    }
  }
}
