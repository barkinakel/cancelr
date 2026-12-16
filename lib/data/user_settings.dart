import 'package:shared_preferences/shared_preferences.dart';

// Settings saved on the device with SharedPreferences,
// so they are still there after the app is closed and opened again.
class UserSettings {
  UserSettings._();

  static const String _reminderKey = 'default_reminder_days';
  static const String _notificationsKey = 'notifications_on';

  static int defaultReminderDays = 3;
  static bool notificationsOn = true;

  // Called once in main() before the app starts.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    defaultReminderDays = prefs.getInt(_reminderKey) ?? 3;
    notificationsOn = prefs.getBool(_notificationsKey) ?? true;
  }

  static Future<void> saveDefaultReminderDays(int days) async {
    defaultReminderDays = days;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_reminderKey, days);
  }

  static Future<void> saveNotificationsOn(bool value) async {
    notificationsOn = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationsKey, value);
  }

  static void reset() {
    defaultReminderDays = 3;
    notificationsOn = true;
  }
}
