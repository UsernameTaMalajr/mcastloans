import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final notifications = FlutterLocalNotificationsPlugin();

  static bool demoMode = false;

  //initialising the notifications by asking the user for permission when the app is launched
  static Future<void> init() async {
    tz.initializeTimeZones();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await notifications.initialize(settings: settings);

    final android = notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  }

  static Future<void> scheduleReminder(
    int id,
    String itemName,
    DateTime dueDateTime,
  ) async {
    //when demoMode is false it will send out the notif one hour before the due date
    final reminderTime = demoMode
        ? DateTime.now().add(const Duration(seconds: 10))
        : dueDateTime.subtract(const Duration(hours: 1));

    //structure of how the notification will look
    await notifications.zonedSchedule(
      id: id,
      title: 'Equipment loan reminder',
      body: demoMode
          ? '$itemName is due soon (demo).'
          : '$itemName is due in one hour.',
      scheduledDate: tz.TZDateTime.from(reminderTime, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'loan_reminders',
          'Loan reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  //cancel a loans scheduled notif
  static Future<void> cancelReminder(int id) async {
    await notifications.cancel(id: id);
  }
}