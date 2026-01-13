import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

class Permissions {
  // -----------------------------
  // Request Location Permission
  // -----------------------------
  static Future<bool> requestLocationPermissions() async {
    final foreground = await Permission.location.request();
    return foreground.isGranted;
  }

  // ---------------------------------------------------------
  // Foreground Service + Notification Permissions (Android)
  // ---------------------------------------------------------
  static Future<void> requestForegroundServicePermissions() async {
    // Android 13+ requires POST_NOTIFICATIONS
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();

    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    if (Platform.isAndroid) {
      // Battery optimization
      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }

      // Exact alarms (optional but recommended for stable repeating tasks)
      if (!await FlutterForegroundTask.canScheduleExactAlarms) {
        await FlutterForegroundTask.openAlarmsAndRemindersSettings();
      }
    }
  }

  // -----------------------------
  // Combined helper
  // -----------------------------
  static Future<void> requestAllPermissions() async {
    await requestLocationPermissions();
    await requestForegroundServicePermissions();
  }
}
