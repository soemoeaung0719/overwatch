import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ✅ ADD THIS

import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'services/background_location_service.dart';
import '../utils/network_status.dart'; // ✅ Network overlay

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: [SystemUiOverlay.top],
  );

  runApp(
    const ProviderScope( // ✅ REQUIRED FOR RIVERPOD
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      // 🔥 Global Overlay Wrapper (UNCHANGED)
      builder: (context, child) {
        return NetworkBannerOverlay(child: child!);
      },

      routes: {
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const HomeScreen(),
        '/profile': (_) => const ProfileScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/map': (_) => const MapScreen(),
        '/settings': (_) => const SettingsScreen(),
      },

      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  Future<void> _handleUser(User? user) async {
    if (user == null) {
      await FlutterForegroundTask.stopService();
    } else {
      await FlutterForegroundTask.stopService();
      await startForegroundLocationService(user.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleUser(user);
        });

        return user == null
            ? const LoginScreen()
            : const HomeScreen();
      },
    );
  }
}
