import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_location/fl_location.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/background_location_service.dart';
import '../utils/permissions.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  bool loading = false;
  late AnimationController animController;
  late Animation<double> fadeAnim;
  bool buttonPressed = false;

  @override
  void initState() {
    super.initState();

    animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    fadeAnim = CurvedAnimation(parent: animController, curve: Curves.easeIn);
    animController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Permissions.requestAllPermissions();
    });
  }

  @override
  void dispose() {
    animController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentLocation(String uid) async {
    try {
      final location = await FlLocation.getLocation();
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final userName = userDoc.data()?['name'] ?? "Unknown";

      final timestamp = DateTime.now();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('locations')
          .doc(timestamp.toIso8601String())
          .set({
        'name': userName,
        'latitude': location.latitude,
        'longitude': location.longitude,
        'timestamp': timestamp,
      });
    } catch (e, s) {
      debugPrint("❌ Error saving current location: $e");
      debugPrintStack(stackTrace: s);
    }
  }

  Future<void> loginWithGoogle() async {
    setState(() {
      loading = true;
      buttonPressed = true;
    });

    try {
      await _googleSignIn.initialize(
        clientId:
            '978988477158-pr43tidm46j34l3uk02dtku1ohcj4m1v.apps.googleusercontent.com',
        serverClientId:
            '978988477158-42t5jlpfdmb3a447lh431hovoado9s22.apps.googleusercontent.com',
      );

      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final uid = userCredential.user!.uid;

      final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
      final snap = await userRef.get();
      if (!snap.exists) {
        await userRef.set({
          'name': userCredential.user?.displayName ?? 'Unknown',
          'email': userCredential.user?.email,
          'photo': userCredential.user?.photoURL,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // ✅ Presence priming (FIXED: no isOnline boolean)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({
        'lastSeen': FieldValue.serverTimestamp(),
        'presence': 'active',
      }, SetOptions(merge: true));

      await _saveCurrentLocation(uid);

      bool granted = false;
      if (await FlLocation.isLocationServicesEnabled) {
        var permission = await FlLocation.checkLocationPermission();
        if (permission == LocationPermission.denied) {
          permission = await FlLocation.requestLocationPermission();
        }
        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          granted = true;
        }
      }

      if (!mounted) return;

      if (granted) {
        await Permissions.requestForegroundServicePermissions();
        await startForegroundLocationService(uid);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Login successful!")),
        );
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Location permission is required.")),
        );
      }
    } catch (e, s) {
      debugPrint("❌ Google sign-in failed: $e");
      debugPrintStack(stackTrace: s);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Google sign-in failed.")),
      );
    } finally {
      if (mounted) setState(() => loading = false);
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => buttonPressed = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 0,
        ),
        body: SafeArea(
          child: FadeTransition(
            opacity: fadeAnim,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Hero(
                        tag: "auth-title",
                        child: Text(
                          "Login with:",
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      AnimatedScale(
                        duration: const Duration(milliseconds: 150),
                        scale: buttonPressed ? 0.93 : 1.0,
                        child: loading
                            ? const CircularProgressIndicator()
                            : ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  shape: const CircleBorder(),
                                  padding: const EdgeInsets.all(12),
                                  backgroundColor: Colors.white,
                                  elevation: 4,
                                ),
                                onPressed: loginWithGoogle,
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/google_sign_in.png',
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
