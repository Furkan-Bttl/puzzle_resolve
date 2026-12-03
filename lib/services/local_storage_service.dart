import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _keyFavorites = 'favorite_puzzles';
  static const String _keyHaptics = 'haptics_enabled';
  static const String _keyNonogramAutoX = 'nonogram_auto_x';

  static bool? _hapticsCache;

  // --- FAVORITES (Empty by default) ---
  static Future< List<String> > getFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_keyFavorites) ?? <String>[];
  }

  static Future<void> setFavorites(List<String> favorites) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyFavorites, favorites);
  }

  // --- HAPTIC FEEDBACK (VIBRATION) ---
  static Future<bool> getHapticsEnabled() async {
    if (_hapticsCache != null) return _hapticsCache!;
    final prefs = await SharedPreferences.getInstance();
    _hapticsCache = prefs.getBool(_keyHaptics) ?? true;
    return _hapticsCache!;
  }

  static Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsCache = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHaptics, enabled);
  }

  static Future<void> triggerHaptic({bool heavy = false}) async {
    final enabled = await getHapticsEnabled();
    if (!enabled) return;
    if (heavy) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  // --- NONOGRAM AUTO-X ---
  static Future<bool> getNonogramAutoX() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyNonogramAutoX) ?? true;
  }

  static Future<void> setNonogramAutoX(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyNonogramAutoX, enabled);
  }

  // --- GAME SAVE & RESUME ---
  static Future<void> saveGame(String gameKey, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_game_$gameKey', jsonEncode(data));
  }

  static Future< Map<String, dynamic>? > loadGame(String gameKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('saved_game_$gameKey');
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearGame(String gameKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_game_$gameKey');
  }

  static const String _keySound = 'sound_enabled';

  static Future<bool> getSoundEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySound) ?? true;
  }

  static Future<void> setSoundEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySound, enabled);
  }
}