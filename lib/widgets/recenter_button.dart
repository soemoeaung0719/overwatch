import 'package:flutter/material.dart';

class RecenterButton extends StatelessWidget {
  final VoidCallback onTap;
  const RecenterButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'recenterButton',
      onPressed: onTap,
      backgroundColor: Colors.green,
      child: const Icon(Icons.my_location, color: Colors.white),
    );
  }
}
