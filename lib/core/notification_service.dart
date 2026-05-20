import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    _initialized = true;
  }

  tz.TZDateTime _toTzDateTime(DateTime dateTime) {
    return tz.TZDateTime.from(dateTime, tz.local);
  }

  Future<void> scheduleDebtReminder({
    required String debtId,
    required String personName,
    required int amountMinor,
    required String currencyCode,
    required DateTime dueDate,
    required bool isOwedToMe,
  }) async {
    await initialize();

    final amount = (amountMinor / 100).toStringAsFixed(2);
    final title = isOwedToMe ? 'Payment due from $personName' : 'Payment due to $personName';
    final body = '$amount $currencyCode — due ${dueDate.day}/${dueDate.month}/${dueDate.year}';

    final scheduledDate = dueDate.subtract(const Duration(days: 1));
    final scheduledTz = _toTzDateTime(
      DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day, 9),
    );

    if (scheduledTz.isBefore(_toTzDateTime(DateTime.now()))) return;

    final payload = jsonEncode({
      'debt_id': debtId,
      'person_name': personName,
    });

    await _plugin.zonedSchedule(
      debtId.hashCode,
      title,
      body,
      scheduledTz,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'debt_reminders',
          'Debt Reminders',
          channelDescription: 'Notifications for upcoming debt due dates',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  Future<void> scheduleOverdueReminder({
    required String debtId,
    required String personName,
    required int amountMinor,
    required String currencyCode,
    required DateTime dueDate,
    required bool isOwedToMe,
  }) async {
    await initialize();

    final amount = (amountMinor / 100).toStringAsFixed(2);
    final title = isOwedToMe ? 'Overdue: $personName' : 'Overdue payment to $personName';
    final body = '$amount $currencyCode — was due ${dueDate.day}/${dueDate.month}/${dueDate.year}';

    final scheduledTz = _toTzDateTime(
      DateTime(dueDate.year, dueDate.month, dueDate.day, 9),
    );

    if (scheduledTz.isBefore(_toTzDateTime(DateTime.now()))) return;

    final payload = jsonEncode({
      'debt_id': debtId,
      'person_name': personName,
    });

    await _plugin.zonedSchedule(
      debtId.hashCode + 1,
      title,
      body,
      scheduledTz,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'debt_overdue',
          'Overdue Debts',
          channelDescription: 'Notifications for overdue debts',
          importance: Importance.max,
          priority: Priority.max,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  Future<void> cancelDebtReminders(String debtId) async {
    await _plugin.cancel(debtId.hashCode);
    await _plugin.cancel(debtId.hashCode + 1);
  }
}
