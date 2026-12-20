import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_lock.dart';
import '../widgets/app_logo.dart';

class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const LockScreen({super.key, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  static const _pinLength = 4;

  String _pin = '';
  String? _error;
  bool _biometric = false;
  bool _busy = false;
  Duration _lockLeft = Duration.zero;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final enabled = await AppLock.biometricEnabled();
    if (!mounted) return;
    setState(() => _biometric = enabled);
    await _refreshLock();
    if (enabled && _lockLeft == Duration.zero) await _tryBiometric();
  }

  /// Reads the lockout from storage and keeps a countdown running while it lasts.
  Future<void> _refreshLock() async {
    final left = await AppLock.lockoutRemaining();
    if (!mounted) return;
    setState(() => _lockLeft = left);
    if (left > Duration.zero) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        _refreshLock();
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _tryBiometric() async {
    if (_busy) return;
    _busy = true;
    final ok = await AppLock.authenticateWithBiometrics();
    _busy = false;
    if (ok && mounted) widget.onUnlocked();
  }

  Future<void> _addDigit(String digit) async {
    if (_busy || _lockLeft > Duration.zero || _pin.length >= _pinLength) {
      return;
    }
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length < _pinLength) return;

    _busy = true;
    final ok = await AppLock.verifyPin(_pin);
    _busy = false;
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _pin = '';
      _error = 'الرمز غير صحيح';
    });
    HapticFeedback.heavyImpact();
    await _refreshLock();
  }

  void _backspace() {
    if (_pin.isEmpty || _lockLeft > Duration.zero) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  String get _message {
    if (_lockLeft > Duration.zero) {
      final s = _lockLeft.inSeconds + 1;
      return 'محاولات كثيرة. انتظر $s ثانية';
    }
    return _error ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = _lockLeft > Duration.zero;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 40),
              const AppLogo(size: 84),
              const SizedBox(height: 16),
              Text('حسابي مقفل', style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'أدخل رمز الدخول للمتابعة',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pinLength, (i) {
                  final filled = i < _pin.length;
                  return Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: theme.colorScheme.primary,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 20,
                child: Text(
                  _message,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
              const Spacer(),
              Opacity(
                opacity: locked ? 0.4 : 1,
                child: _keypad(theme),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _keypad(ThemeData theme) {
    Widget digit(String d) => _KeyButton(
          onTap: () => _addDigit(d),
          child: Text(
            d,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        );

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      childAspectRatio: 1.6,
      children: [
        for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9']) digit(d),
        _biometric
            ? _KeyButton(
                onTap: _tryBiometric,
                child: Icon(Icons.fingerprint,
                    size: 32, color: theme.colorScheme.primary),
              )
            : const SizedBox.shrink(),
        digit('0'),
        _KeyButton(
          onTap: _backspace,
          child: const Icon(Icons.backspace_outlined),
        ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const _KeyButton({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(40),
      onTap: onTap,
      child: Center(child: child),
    );
  }
}
