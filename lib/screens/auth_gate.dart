import 'package:flutter/material.dart';

import '../services/app_lock.dart';
import '../services/app_settings.dart';
import 'home_screen.dart';
import 'lock_screen.dart';
import 'terms_screen.dart';

/// Start-up gate, in order:
/// 1. Lock screen, if a PIN is set (again after each return from background).
/// 2. Terms of use, until the owner accepts them.
/// 3. The home screen.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  bool _ready = false;
  bool _locked = false;
  bool _termsAccepted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkInitialState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkInitialState() async {
    final enabled = await AppLock.isEnabled();
    final accepted = await AppSettings.termsAccepted();
    if (!mounted) return;
    setState(() {
      _locked = enabled;
      _termsAccepted = accepted;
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
    if (!_termsAccepted) {
      return TermsScreen(
        onAccepted: () => setState(() => _termsAccepted = true),
      );
    }
    return const HomeScreen();
  }
}
