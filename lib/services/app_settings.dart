import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  AppSettings._();

  static const _shopKey = 'shop_name';
  static const _autoSmsKey = 'auto_sms';
  static const _smsModeKey = 'sms_mode';
  /// Empty until the owner sets it. Messages to customers are signed with it.
  static const defaultShopName = '';

  /// 'direct': the app sends the SMS itself (Android).
  /// 'composer': the messaging app opens with the text ready, and the owner
  /// presses send. The message then appears in the phone's messaging app.
  static Future<String> smsMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_smsModeKey) ?? 'direct';
  }

  /// Version of the terms of use the owner accepted. Bump it when they change.
  static const termsVersion = 1;
  static const _termsKey = 'terms_accepted_version';

  static Future<bool> termsAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(_termsKey) ?? 0) >= termsVersion;
  }

  static Future<void> acceptTerms() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_termsKey, termsVersion);
  }

  static Future<String> shopName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = (prefs.getString(_shopKey) ?? '').trim();
    // Older versions saved the app name here by default. That is not a shop name.
    return name == 'حسابي' ? '' : name;
  }

  static Future<bool> autoSms() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSmsKey) ?? true;
  }

  static Future<void> save({
    required String shopName,
    required bool autoSms,
    required String smsMode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shopKey, shopName);
    await prefs.setBool(_autoSmsKey, autoSms);
    await prefs.setString(_smsModeKey, smsMode);
  }
}
