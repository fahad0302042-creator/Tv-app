import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  static const _kResolverBaseUrl = 'resolver_base_url';
  static const _kAutoFetch = 'auto_fetch';

  Future<String?> resolverBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kResolverBaseUrl);
  }

  Future<void> setResolverBaseUrl(String value) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_kResolverBaseUrl);
    } else {
      await prefs.setString(_kResolverBaseUrl, trimmed);
    }
  }

  Future<bool> autoFetch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAutoFetch) ?? true;
  }

  Future<void> setAutoFetch(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoFetch, value);
  }
}
