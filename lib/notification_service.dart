import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import 'models.dart';
import 'providers.dart';

class NotificationService {
  NotificationService._();

  static final instance = NotificationService._();
  static const _channelId = 'finance_reminders';
  static const _channelName = 'Pengingat keuangan';
  static const _dailyReminderId = 1;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone));
    final initialized = await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    if (initialized != true) {
      throw StateError('Notifikasi DompetKU gagal diinisialisasi.');
    }
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (!_initialized) await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> syncAll(FinanceState state) async {
    if (!_initialized) return;
    if (state.dailyReminderEnabled) {
      await _scheduleDailyReminder(
        hour: state.dailyReminderHour,
        minute: state.dailyReminderMinute,
      );
    } else {
      await _plugin.cancel(_dailyReminderId);
    }

    for (final credit in state.credits) {
      await _cancelCreditReminders(credit.id);
      if (state.creditRemindersEnabled && credit.paidCount < credit.tenor) {
        await _scheduleCreditReminders(
          credit,
          hour: state.creditReminderHour,
          minute: state.creditReminderMinute,
        );
      }
    }
  }

  Future<void> showBudgetAlert(String category, int threshold) async {
    if (!_initialized) await initialize();
    await _plugin.show(
      900000 + threshold,
      'Peringatan anggaran',
      'Pengeluaran kategori $category mencapai $threshold% dari anggaran.',
      _notificationDetails,
      payload: 'budget:$threshold',
    );
  }

  Future<void> _scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    final now = timezone.TZDateTime.now(timezone.local);
    var reminder = timezone.TZDateTime(
      timezone.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!reminder.isAfter(now)) {
      reminder = reminder.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      _dailyReminderId,
      'Catat transaksi hari ini',
      'Luangkan waktu sebentar untuk memperbarui catatan keuanganmu.',
      reminder,
      _notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'daily-reminder',
    );
  }

  Future<void> _scheduleCreditReminders(
    Credit credit, {
    required int hour,
    required int minute,
  }) async {
    final dueDate = credit.nextDueDate;
    final now = DateTime.now();
    for (final daysBefore in const [3, 1]) {
      final reminderDate = DateTime(
        dueDate.year,
        dueDate.month,
        dueDate.day - daysBefore,
        hour,
        minute,
      );
      if (!reminderDate.isAfter(now)) continue;
      final id = _creditNotificationId(credit.id, daysBefore);
      await _plugin.zonedSchedule(
        id,
        'Pengingat cicilan DompetKU',
        'Cicilan ${credit.name} sebesar Rp ${credit.monthlyPayment.toStringAsFixed(0)} jatuh tempo ${daysBefore == 1 ? 'besok' : 'dalam 3 hari'}.',
        timezone.TZDateTime.from(reminderDate, timezone.local),
        _notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'credit:${credit.id}',
      );
    }
  }

  Future<void> _cancelCreditReminders(String creditId) async {
    await _plugin.cancel(_creditNotificationId(creditId, 3));
    await _plugin.cancel(_creditNotificationId(creditId, 1));
  }

  int _creditNotificationId(String creditId, int daysBefore) {
    var hash = 0;
    for (final unit in creditId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 1000000 + (hash % 1000000000) * 2 + (daysBefore == 1 ? 1 : 0);
  }

  NotificationDetails get _notificationDetails => const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Pengingat anggaran, cicilan, dan pencatatan harian.',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
}
