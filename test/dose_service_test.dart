import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:medtracker/models/models.dart';
import 'package:medtracker/services/dose_service.dart';
import 'package:medtracker/services/notification_service.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  late Directory dir;
  final service = DoseService();
  final morning = DateTime(2026, 1, 10, 7);

  setUpAll(() {
    tz.initializeTimeZones();
    Hive.registerAdapter(MedicineAdapter());
    Hive.registerAdapter(DoseLogAdapter());
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mediary');
    Hive.init(dir.path);
    await Hive.openBox<Medicine>('medicines');
    await Hive.openBox<DoseLog>('dose_logs');
    await Hive.openBox('settings');
    final m = Medicine(
        id: 'a', name: 'Test', dosage: '5', times: ['08:00', '20:00'])
      ..stockCount = 10;
    await Hive.box<Medicine>('medicines').add(m);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  List<DoseLog> logs() => Hive.box<DoseLog>('dose_logs').values.toList();
  Medicine medicine() => Hive.box<Medicine>('medicines').values.first;

  test('creates one pending dose per time, once', () async {
    await service.sync(now: morning);
    await service.sync(now: morning);
    expect(logs().length, 2);
    expect(logs().every((l) => l.status == 'pending'), isTrue);
  });

  test('ticking a dose uses stock, unticking returns it', () async {
    await service.sync(now: morning);
    await service.toggle(logs().first);
    expect(logs().first.status, 'done');
    expect(medicine().stockCount, 9);
    await service.toggle(logs().first);
    expect(logs().first.status, 'pending');
    expect(medicine().stockCount, 10);
  });

  test('unticked doses and skipped days become missed', () async {
    await service.sync(now: morning);
    await service.sync(now: DateTime(2026, 1, 12, 7));
    expect(logs().where((l) => l.status == 'missed').length, 4);
    expect(logs().where((l) => l.status == 'pending').length, 2);
  });

  test('changing the schedule replaces unticked doses', () async {
    await service.sync(now: morning);
    medicine().times = ['09:00'];
    await medicine().save();
    await service.sync(now: morning);
    expect(logs().single.scheduledTime, DateTime(2026, 1, 10, 9));
  });

  test('reminders use the time on the phone', () {
    final next = NotificationService.nextOccurrence(8, 0, now: morning);
    expect(next.isAtSameMomentAs(DateTime(2026, 1, 10, 8)), isTrue);
    final tomorrow = NotificationService.nextOccurrence(6, 0, now: morning);
    expect(tomorrow.isAtSameMomentAs(DateTime(2026, 1, 11, 6)), isTrue);
  });
}
