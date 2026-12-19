import 'package:flutter/material.dart';

import '../services/app_lock.dart';
import 'home_screen.dart';
import 'lock_screen.dart';

/// Shows the lock screen on launch and whenever the app returns from the
/// background, if a PIN is set. Otherwise shows the home screen directly.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  bool _ready = false;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkInitialLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkInitialLock() async {
    final enabled = await AppLock.isEnabled();
    if (!mounted) return;
    setState(() {
      _locked = enabled;
      _ready = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      AppLock.isEnabled().then((enabled) {
        if (enabled && mounted) setState(() => _locked = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_locked) {
      return LockScreen(onUnlocked: () => setState(() => _locked = false));
    }
    return const HomeScreen();
  }
}
