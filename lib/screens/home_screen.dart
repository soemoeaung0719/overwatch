import 'package:flutter/material.dart';
import '../widgets/settings_button.dart';
import '../widgets/notifications_button.dart';
import '../widgets/profile_button.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(100),
        child: AppBar(
          automaticallyImplyLeading: false,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              // LEFT
              ProfileButton(),

              // CENTER (optional, can be empty or a title)
              SizedBox.shrink(),

              // RIGHT
              Row(
                children: [
                  NotificationsButton(hasUnread: true),
                  SettingsButton(),
                ],
              ),
            ],
          ),
        ),
      ),
      body: const Center(
        child: Text("Home Screen Content"),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.pushNamed(context, '/map');
        },
        backgroundColor: Colors.blue,
        child: const Icon(Icons.map, color: Colors.white),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
