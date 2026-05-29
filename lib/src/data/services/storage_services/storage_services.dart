import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  StorageService._();

  static const _accessTokenKey = 'emp_access_tokenT1';
  static const _refreshTokenKey = 'emp_refresh_tokenT2';

  static Future<void> saveTokens({
    String? accessToken,
    String? refreshToken,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (accessToken != null) {
        await prefs.setString(_accessTokenKey, accessToken);
      }

      if (refreshToken != null) {
        await prefs.setString(_refreshTokenKey, refreshToken);
      }
    } catch (e) {
      log('saveTokens error: $e');
    }
  }

  static Future<String?> getAccessToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return prefs.getString(_accessTokenKey);
    } catch (e) {
      log('getAccessToken error: $e');
      return null;
    }
  }

  static Future<String?> getRefreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return prefs.getString(_refreshTokenKey);
    } catch (e) {
      log('getRefreshToken error: $e');
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove(_accessTokenKey);
      await prefs.remove(_refreshTokenKey);
    } catch (e) {
      log('clear error: $e');
    }
  }
}
