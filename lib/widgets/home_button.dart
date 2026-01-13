import 'package:flutter/material.dart';

class HomeButton extends StatelessWidget {
  final VoidCallback onTap;
  const HomeButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'homeButton',
      onPressed: onTap,
      backgroundColor: Colors.blue,
      child: const Icon(Icons.home, color: Colors.white),
    );
  }
}
