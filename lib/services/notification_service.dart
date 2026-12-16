import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/user_settings.dart';
import '../models/subscription.dart';
import '../utils/date_utils.dart';

// Schedules a local reminder on the phone for each active or kept entry.
class NotificationService {
  static const int _reminderHour = 10;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _isReady = false;
  Future<void> _lastSync = Future.value();

  // Replaces all reminders, so edited or removed entries stay correct.
  // Each sync waits for the one before it.
  Future<void> sync(List<Subscription> entries) {
    _lastSync = _lastSync.then((_) async {
      try {
        await _replaceAll(entries);
      } catch (_) {
        // The app must keep working even if reminders cannot be set.
      }
    });
    return _lastSync;
  }

  Future<void> _replaceAll(List<Subscription> entries) async {
    await _init();
    await _plugin.cancelAll();
    if (!UserSettings.notificationsOn || entries.isEmpty) return;

    await _askPermission();
    for (final entry in entries) {
      final time = reminderTime(entry, DateTime.now());
      if (time == null) continue;

      await _plugin.zonedSchedule(
        id: entry.id.hashCode & 0x7fffffff,
        title: reminderTitle(entry, time),
        body: '${entry.priceLabel} on ${shortDate(entry.endDate)}. '
            'Cancel it or keep it?',
        scheduledDate: tz.TZDateTime.from(time, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'Reminders',
            channelDescription: 'Before a trial ends or a payment is due',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> _init() async {
    if (_isReady) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _isReady = true;
  }

  // Android 13 and above ask the user once.
  Future<void> _askPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  // Uses the entry's own setting; if that day has passed, tries
  // one day before and then the end date itself.
  static DateTime? reminderTime(Subscription entry, DateTime now) {
    final end = entry.endDate;
    for (final days in [entry.reminderDaysBefore, 1, 0]) {
      final time = DateTime(end.year, end.month, end.day - days, _reminderHour);
      if (time.isAfter(now)) return time;
    }
    return null;
  }

  static String reminderTitle(Subscription entry, DateTime time) {
    final days = entry.daysLeft(time);
    if (days == 0) return '${entry.name} ends today';
    return '${entry.name}: $days ${days == 1 ? 'day' : 'days'} left';
  }
}
