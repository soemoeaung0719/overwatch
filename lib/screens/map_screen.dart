import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_location/fl_location.dart';
import '../widgets/home_button.dart';
import '../widgets/recenter_button.dart';
import '../widgets/my_location_marker.dart';
import '../widgets/other_users_marker.dart';

class MapScreen extends StatefulWidget {
  final MapController? mapController;
  const MapScreen({super.key, this.mapController});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  late final MapController _mapController;

  Marker? _myMarker;
  LatLng? _currentPosition;

  final Map<String, Marker> _otherUserMarkers = {};
  final Map<String, StreamSubscription<QuerySnapshot>> _userSubscriptions = {};
  final Map<String, StreamSubscription<DocumentSnapshot>>
      _presenceSubscriptions = {};
  final Map<String, Timestamp> _userLastSeen = {};
  final Map<String, ValueNotifier<String>> _lastSeenNotifiers = {};

  StreamSubscription<Location>? _positionStream;
  AnimationController? _animationController;
  LatLng? _previousPosition;
  LatLng? _targetPosition;

  LatLng _mapCenter = const LatLng(16.8409, 96.1735);
  double _mapZoom = 13.0;

  bool _initialCentered = false;
  Timer? _lastSeenTimer;

  static const int onlineThresholdSeconds = 60;

  @override
  void initState() {
    super.initState();

    _mapController = widget.mapController ?? MapController();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_animateMarker);

    _listenToAllUsers();
    _startPositionStream();

    _lastSeenTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      for (var entry in _lastSeenNotifiers.entries) {
        entry.value.value = _computeTimeAgo(entry.key);
      }
    });
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _animationController?.dispose();
    _cancelAllUserSubscriptions();
    _lastSeenTimer?.cancel();

    for (var notifier in _lastSeenNotifiers.values) {
      notifier.dispose();
    }
    super.dispose();
  }

  void _startPositionStream() async {
    if (!await FlLocation.isLocationServicesEnabled) return;

    var permission = await FlLocation.checkLocationPermission();
    if (permission == LocationPermission.denied) {
      permission = await FlLocation.requestLocationPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    _positionStream = FlLocation.getLocationStream().listen((loc) {
      final LatLng newPos = LatLng(loc.latitude, loc.longitude);

      if (_currentPosition == null) {
        _currentPosition = newPos;
        _myMarker = MyLocationMarker.build(newPos);

        if (!_initialCentered) {
          _animatedMapMove(newPos, 15.0);
          _initialCentered = true;
        }

        setState(() {});
      } else {
        _previousPosition = _currentPosition;
        _targetPosition = newPos;
        _animationController?.forward(from: 0.0);
      }

      _currentPosition = newPos;
    });
  }

  void _animateMarker() {
    if (_previousPosition == null || _targetPosition == null) return;

    final t = _animationController!.value;

    final lat = _previousPosition!.latitude +
        (_targetPosition!.latitude - _previousPosition!.latitude) * t;
    final lng = _previousPosition!.longitude +
        (_targetPosition!.longitude - _previousPosition!.longitude) * t;

    setState(() {
      _myMarker = MyLocationMarker.build(LatLng(lat, lng));
    });
  }

  String _computeTimeAgo(String uid) {
    final timestamp = _userLastSeen[uid];
    if (timestamp == null) return 'Last Seen: Unknown';

    final diff = DateTime.now().difference(timestamp.toDate());

    if (diff.inSeconds <= onlineThresholdSeconds) {
      return 'Online';
    }
    if (diff.inMinutes < 60) {
      return 'Last Seen: ${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return 'Last Seen: ${diff.inHours}h ago';
    }
    return 'Last Seen: ${diff.inDays}d ago';
  }

  void _listenToAllUsers() async {
    final currentUserUid = FirebaseAuth.instance.currentUser?.uid;

    final usersSnapshot =
        await FirebaseFirestore.instance.collection('users').get();

    for (var userDoc in usersSnapshot.docs) {
      final uid = userDoc.id;
      if (uid == currentUserUid) continue;
      if (_userSubscriptions.containsKey(uid)) continue;

      // ✅ Presence listener (lastSeen only)
      final presenceSub = userDoc.reference.snapshots().listen((doc) {
        final data = doc.data();
        if (data == null) return;

        final Timestamp? lastSeen = data['lastSeen'];
        if (lastSeen != null) {
          _userLastSeen[uid] = lastSeen;
        }

        _lastSeenNotifiers.putIfAbsent(
          uid,
          () => ValueNotifier(_computeTimeAgo(uid)),
        );

        _lastSeenNotifiers[uid]!.value = _computeTimeAgo(uid);
      });

      _presenceSubscriptions[uid] = presenceSub;

      final cutoff = DateTime.now().subtract(const Duration(hours: 24));

      final sub = userDoc.reference
          .collection('locations')
          .where('timestamp', isGreaterThan: cutoff)
          .orderBy('timestamp', descending: true)
          .limit(1)
          .snapshots()
          .listen((snapshot) {
        if (snapshot.docs.isEmpty) return;

        final data = snapshot.docs.first.data();

        final lat = data['latitude'];
        final lng = data['longitude'];
        final name = userDoc.data()['name'] ?? 'Unknown';

        final marker = OtherUsersMarker.build(
          point: LatLng(lat, lng),
          name: name,
          lastSeenNotifier: _lastSeenNotifiers[uid]!,
        );

        setState(() {
          _otherUserMarkers[uid] = marker;
        });
      });

      _userSubscriptions[uid] = sub;
    }
  }

  void _cancelAllUserSubscriptions() {
    for (var sub in _userSubscriptions.values) {
      sub.cancel();
    }
    for (var sub in _presenceSubscriptions.values) {
      sub.cancel();
    }
    _userSubscriptions.clear();
    _presenceSubscriptions.clear();
  }

  void _recenterMap() {
    if (_myMarker != null) {
      _animatedMapMove(_myMarker!.point, 15.0);
    }
  }

  void _animatedMapMove(LatLng dest, double zoom) {
    final latTween = Tween(begin: _mapCenter.latitude, end: dest.latitude);
    final lngTween = Tween(begin: _mapCenter.longitude, end: dest.longitude);
    final zoomTween = Tween(begin: _mapZoom, end: zoom);

    final controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    final animation =
        CurvedAnimation(parent: controller, curve: Curves.easeInOut);

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter = _currentPosition ?? _mapCenter;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: _mapZoom,
              minZoom: 3,
              maxZoom: 18,
              onPositionChanged: (position, _) {
                _mapCenter = position.center;
                _mapZoom = position.zoom;
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.overwatch',
              ),
              if (_otherUserMarkers.isNotEmpty)
                MarkerLayer(
                  markers: _otherUserMarkers.values.toList(),
                  rotate: true,
                ),
              if (_myMarker != null)
                MarkerLayer(
                  markers: [_myMarker!],
                  rotate: true,
                ),
            ],
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: HomeButton(
              onTap: () => Navigator.pop(context, '/home'),
            ),
          ),
          Positioned(
            bottom: 16,
            left: 16,
            child: RecenterButton(onTap: _recenterMap),
          ),
        ],
      ),
    );
  }
}
