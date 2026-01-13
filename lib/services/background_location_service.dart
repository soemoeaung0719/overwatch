import 'dart:async';
import 'dart:math';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:fl_location/fl_location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../firebase_options.dart';

Future<void> startForegroundLocationService(String uid) async {
  await FlutterForegroundTask.saveData(key: 'uid', value: uid);

  final prefs = await SharedPreferences.getInstance();
  final intervalSeconds = prefs.getInt('location_update_interval') ?? 60;

  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'location_channel',
      channelName: 'Background Location',
      channelDescription: 'Tracks user location periodically',
      channelImportance: NotificationChannelImportance.HIGH,
      priority: NotificationPriority.HIGH,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(intervalSeconds * 1000),
      autoRunOnBoot: true,
      allowWakeLock: true,
      allowWifiLock: true,
    ),
  );

  await FlutterForegroundTask.startService(
    notificationTitle: 'Location Tracker',
    notificationText: 'Sharing your location with others...',
    notificationIcon:
        const NotificationIcon(metaDataName: 'ic_foreground_notification'),
    callback: startCallback,
  );
}

Future<void> restartForegroundLocationService(String uid) async {
  if (await FlutterForegroundTask.isRunningService) {
    await FlutterForegroundTask.stopService();
  }
  await startForegroundLocationService(uid);
}

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(LocationTaskHandler());
}

class LocationTaskHandler extends TaskHandler {
  String? uid;
  Location? lastLocation;
  int minDistance = 25;

  // ✅ Heartbeat control
  DateTime? _lastHeartbeat;
  static const int heartbeatIntervalSeconds = 60;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    uid = await FlutterForegroundTask.getData<String>(key: 'uid');

    final prefs = await SharedPreferences.getInstance();
    minDistance = prefs.getInt('location_min_distance') ?? 25;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      print('✅ Firebase initialized in background isolate');
    } catch (e) {
      print('⚠️ Firebase init failed in background isolate: $e');
    }
  }

  @override
  Future<void> onRepeatEvent(DateTime timestamp) async {
    if (uid == null) return;

    try {
      final now = DateTime.now();

      // ✅ HEARTBEAT (timestamp-based presence)
      if (_lastHeartbeat == null ||
          now.difference(_lastHeartbeat!).inSeconds >=
              heartbeatIntervalSeconds) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set({
          'lastSeen': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        _lastHeartbeat = now;
        print('💓 Heartbeat sent ($uid)');
      }

      if (!await FlLocation.isLocationServicesEnabled) return;

      LocationPermission permission =
          await FlLocation.checkLocationPermission();
      if (permission == LocationPermission.denied) {
        permission = await FlLocation.requestLocationPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        print('⚠️ Location permission denied');
        return;
      }

      final location = await FlLocation.getLocation();

      if (lastLocation != null) {
        final distance = _distanceBetween(
          lastLocation!.latitude,
          lastLocation!.longitude,
          location.latitude,
          location.longitude,
        );

        if (distance < minDistance) {
          print(
              "⏭ Skipped write — moved only ${distance.toStringAsFixed(1)}m (minDistance=$minDistance)");
          return;
        }
      }

      lastLocation = location;

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final userName = userDoc.data()?['name'] ?? 'Unknown';

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('locations')
          .doc(now.toIso8601String())
          .set({
        'name': userName,
        'latitude': location.latitude,
        'longitude': location.longitude,
        'timestamp': now,
      });

      print(
          '📍 Location saved ($uid) — moved enough (≥${minDistance}m) at $now');

      final cutoff = now.subtract(const Duration(hours: 24));
      final oldRecords = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('locations')
          .where('timestamp', isLessThan: cutoff)
          .get();

      for (final doc in oldRecords.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      print('⚠️ Location update failed: $e');
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    if (uid == null) return;

    try {
      // ❌ No isOnline here — just record last activity time
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      print('🔕 Foreground service destroyed ($uid)');
    } catch (e) {
      print('⚠️ Failed on destroy: $e');
    }
  }

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationButtonPressed(String id) {}
}

double _distanceBetween(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const earthRadius = 6371000;
  final dLat = _degToRad(lat2 - lat1);
  final dLon = _degToRad(lon2 - lon1);

  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_degToRad(lat1)) *
          cos(_degToRad(lat2)) *
          sin(dLon / 2) *
          sin(dLon / 2);

  return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a));
}

double _degToRad(double deg) => deg * (pi / 180);
