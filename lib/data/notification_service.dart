import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../domain/reminder.dart';

/// Local notifications for bill reminders. All failures are swallowed:
/// a notification problem must never break the app.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(settings);
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  int _idFor(BillReminder r) => 1000 + (r.id ?? r.title.hashCode.abs() % 100000);

  Future<void> scheduleReminder(BillReminder r, String moneyText) async {
    await init();
    if (!_ready) return;
    try {
      await cancelReminder(r);
      if (r.isPaid) return;
      // Notify at 9 AM local time on the due date; if that moment has
      // passed but the bill is still unpaid, notify tomorrow 9 AM.
      var when = DateTime(r.dueDate.year, r.dueDate.month, r.dueDate.day, 9);
      if (when.isBefore(DateTime.now())) {
        final t = DateTime.now().add(const Duration(days: 1));
        when = DateTime(t.year, t.month, t.day, 9);
      }
      // TZDateTime from the UTC instant schedules the correct moment
      // in any local timezone without needing the device zone name.
      final scheduled = tz.TZDateTime.from(when.toUtc(), tz.UTC);
      await _plugin.zonedSchedule(
        _idFor(r),
        'Bill due: ${r.title}',
        '$moneyText due on ${r.dueDate.day}/${r.dueDate.month}/${r.dueDate.year}',
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'bill_reminders',
            'Bill Reminders',
            channelDescription: 'Reminders for upcoming bills',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint('Schedule reminder failed: $e');
    }
  }

  Future<void> cancelReminder(BillReminder r) async {
    try {
      await _plugin.cancel(_idFor(r));
    } catch (_) {}
  }

  Future<void> showBudgetAlert(String title, String body) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(900001, title, body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'budget_alerts', 'Budget Alerts',
              channelDescription: 'Alerts when budget is almost used',
              importance: Importance.high, priority: Priority.high),
            iOS: DarwinNotificationDetails(),
          ));
    } catch (e) { debugPrint('Budget alert failed: $e'); }
  }

  Future<void> rescheduleAll(List<BillReminder> reminders,
      String Function(double) money) async {
    for (final r in reminders) {
      await scheduleReminder(r, money(r.amount));
    }
  }
}
