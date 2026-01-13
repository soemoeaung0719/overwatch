import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/background_location_service.dart';
import '../widgets/settings_card.dart';
import '../widgets/signout_button.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _selectedInterval = 60;
  int _selectedDistance = 25;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _selectedInterval = prefs.getInt('location_update_interval') ?? 60;
      _selectedDistance = prefs.getInt('location_min_distance') ?? 25;
    });
  }

  Future<void> _saveInterval(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('location_update_interval', value);
    setState(() => _selectedInterval = value);

    final userUid = FirebaseAuth.instance.currentUser?.uid;
    if (userUid != null) {
      await restartForegroundLocationService(userUid);
    }
  }

  Future<void> _saveDistance(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('location_min_distance', value);
    setState(() => _selectedDistance = value);

    final userUid = FirebaseAuth.instance.currentUser?.uid;
    if (userUid != null) {
      await restartForegroundLocationService(userUid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Settings'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SettingsCard(
              title: 'Location Update Interval',
              subtitle: 'How often location updates',
              selectedValue: _selectedInterval,
              unit: 'seconds',
              options: {15, 30, 45, 60},
              recommendedValue: 60,
              onValueChanged: _saveInterval,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            child: SettingsCard(
              title: 'Minimum Distance',
              subtitle: 'Minimum distance to save a new location point',
              selectedValue: _selectedDistance,
              unit: 'meters',
              options: {10, 15, 20, 25},
              recommendedValue: 25,
              onValueChanged: _saveDistance,
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: SignOutButton(width: screenWidth * 0.9),
          ),
        ],
      ),
    );
  }
}
