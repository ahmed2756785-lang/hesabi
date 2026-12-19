import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  AppSettings._();

  static const _shopKey = 'shop_name';
  static const _autoSmsKey = 'auto_sms';
  static const defaultShopName = 'حسابي';

  static Future<String> shopName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_shopKey) ?? defaultShopName;
  }

  static Future<bool> autoSms() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSmsKey) ?? true;
  }

  static Future<void> save({
    required String shopName,
    required bool autoSms,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shopKey, shopName);
    await prefs.setBool(_autoSmsKey, autoSms);
  }
}
