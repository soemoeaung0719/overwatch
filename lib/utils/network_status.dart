import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkBannerOverlay extends StatefulWidget {
  final Widget child;
  const NetworkBannerOverlay({required this.child, super.key});

  @override
  State<NetworkBannerOverlay> createState() => _NetworkBannerOverlayState();
}

class _NetworkBannerOverlayState extends State<NetworkBannerOverlay>
    with SingleTickerProviderStateMixin {
  final Connectivity _connectivity = Connectivity();

  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  bool _isOffline = false;
  bool _showOnlineBanner = false; // Green banner flag

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 280),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );
  }

  void _updateBanner(bool offline) {
    if (offline && !_isOffline) {
      // Went offline
      _isOffline = true;
      _showOnlineBanner = false;
      _controller.forward();
      setState(() {});
    } else if (!offline && _isOffline) {
      // Came back online
      _isOffline = false;
      _controller.reverse();
      setState(() {});

      // Show green banner for 1 second
      _showGreenBanner();
    }
  }

  void _showGreenBanner() async {
    setState(() => _showOnlineBanner = true);

    await Future.delayed(const Duration(seconds: 1));

    if (mounted) {
      setState(() => _showOnlineBanner = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ConnectivityResult>>(
      stream: _connectivity.onConnectivityChanged,
      builder: (context, snapshot) {
        final results = snapshot.data;
        final offline = results != null &&
            results.contains(ConnectivityResult.none);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _updateBanner(offline);
        });

        return Column(
          children: [
            // 🔥 RED "No Internet" Banner
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: _isOffline ? 80 : 0,
              child: _isOffline
                  ? FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Container(
                          color: Colors.red,
                          child: SafeArea(
                            bottom: false,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.wifi_off,
                                    color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  "No Internet Connection",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : null,
            ),

            // 🔥 GREEN "Back Online" Banner (Auto hide)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: _showOnlineBanner ? 80 : 0,
              child: _showOnlineBanner
                  ? Container(
                      color: Colors.green,
                      child: SafeArea(
                        bottom: false,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.wifi,
                                color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Text(
                              "Back Online",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : null,
            ),

            // Main content (app screens)
            Expanded(child: widget.child),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
