import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// PIN and biometric lock for the app.
///
/// - The PIN is never stored in plain text. It is derived with PBKDF2-SHA256
///   and a random salt, so a stolen settings file cannot be reversed quickly.
/// - After 5 wrong attempts the PIN is locked for a while, and the lock grows
///   with every further 5 failures.
class AppLock {
  AppLock._();

  static const _hashKey = 'lock_pin_hash';
  static const _saltKey = 'lock_pin_salt';
  static const _kdfKey = 'lock_pin_kdf';
  static const _bioKey = 'lock_biometric';
  static const _failKey = 'lock_fail_count';
  static const _untilKey = 'lock_until_ms';

  static const _kdfName = 'pbkdf2-sha256-10000';
  static const _iterations = 10000;
  static const _failuresPerStep = 5;
  static const _lockSecondsPerStep = 60;

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_hashKey);
  }

  static Future<bool> biometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_bioKey) ?? false;
  }

  static Future<void> setBiometricEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bioKey, value);
  }

  static Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final salt = _newSalt();
    await prefs.setString(_saltKey, salt);
    await prefs.setString(_hashKey, _derive(salt, pin));
    await prefs.setString(_kdfKey, _kdfName);
    await _resetFailures(prefs);
  }

  /// How long until another PIN attempt is allowed (zero when not locked).
  static Future<Duration> lockoutRemaining() async {
    final prefs = await SharedPreferences.getInstance();
    final left = (prefs.getInt(_untilKey) ?? 0) -
        DateTime.now().millisecondsSinceEpoch;
    return left > 0 ? Duration(milliseconds: left) : Duration.zero;
  }

  /// Checks the PIN. Wrong attempts are counted, and during a lockout every
  /// attempt is refused without being checked.
  static Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    if (await lockoutRemaining() > Duration.zero) return false;

    final salt = prefs.getString(_saltKey);
    final stored = prefs.getString(_hashKey);
    if (salt == null || stored == null) return false;

    // PINs saved by older versions used a plain salted SHA-256.
    final legacy = prefs.getString(_kdfKey) == null;
    final matches = legacy
        ? _sameText(_legacyHash(salt, pin), stored)
        : _sameText(_derive(salt, pin), stored);

    if (matches) {
      if (legacy) await setPin(pin); // upgrade to the stronger hash
      await _resetFailures(prefs);
      return true;
    }

    final fails = (prefs.getInt(_failKey) ?? 0) + 1;
    await prefs.setInt(_failKey, fails);
    if (fails >= _failuresPerStep) {
      final seconds = _lockSecondsPerStep * (fails ~/ _failuresPerStep);
      await prefs.setInt(
        _untilKey,
        DateTime.now().millisecondsSinceEpoch + seconds * 1000,
      );
    }
    return false;
  }

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_hashKey);
    await prefs.remove(_saltKey);
    await prefs.remove(_kdfKey);
    await prefs.remove(_bioKey);
    await _resetFailures(prefs);
  }

  static Future<bool> biometricAvailable() async {
    try {
      final auth = LocalAuthentication();
      return await auth.isDeviceSupported() && await auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticateWithBiometrics() async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: 'تأكيد هويتك لفتح حسابي',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<void> _resetFailures(SharedPreferences prefs) async {
    await prefs.remove(_failKey);
    await prefs.remove(_untilKey);
  }

  static String _legacyHash(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  static String _derive(String salt, String pin) => base64Url.encode(
        _pbkdf2(utf8.encode(pin), utf8.encode(salt), _iterations),
      );

  /// PBKDF2 with HMAC-SHA256 producing one 32-byte block.
  static List<int> _pbkdf2(List<int> password, List<int> salt, int rounds) {
    final hmac = Hmac(sha256, password);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final result = List<int>.from(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result;
  }

  /// Compares without stopping at the first different character.
  static bool _sameText(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String _newSalt() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    return base64Url.encode(bytes);
  }
}
