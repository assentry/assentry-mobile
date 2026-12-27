import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This phone's own preferences. Each applies the moment it changes.
class Settings extends ChangeNotifier {
  Settings._();
  static final instance = Settings._();

  late SharedPreferences _prefs;

  /// A palette id, or "auto" to follow the phone (Navy by day, Midnight at night).
  String theme = 'auto';
  bool haptics = true;
  bool reduceMotion = false;

  /// The person's own switch for notifications on this phone (the phone's permission is separate).
  bool notifications = true;

  /// The chosen ring tone. The account holds it; this is this phone's copy,
  /// for ringing while the app is open.
  String ringTone = 'chime';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    theme = _prefs.getString('theme') ?? 'auto';
    haptics = _prefs.getBool('haptics') ?? true;
    reduceMotion = _prefs.getBool('reduceMotion') ?? false;
    notifications = _prefs.getBool('notifications') ?? true;
    ringTone = _prefs.getString('ringTone') ?? 'chime';
  }

  Future<void> setRingTone(String tone) async {
    if (tone == ringTone) return;
    ringTone = tone;
    await _prefs.setString('ringTone', tone);
    notifyListeners();
  }

  Future<void> setTheme(String id) async {
    theme = id;
    await _prefs.setString('theme', id);
    notifyListeners();
  }

  Future<void> setHaptics(bool on) async {
    haptics = on;
    await _prefs.setBool('haptics', on);
    notifyListeners();
  }

  Future<void> setNotifications(bool on) async {
    notifications = on;
    await _prefs.setBool('notifications', on);
    notifyListeners();
  }

  Future<void> setReduceMotion(bool on) async {
    reduceMotion = on;
    await _prefs.setBool('reduceMotion', on);
    notifyListeners();
  }

  /// Rings already shown on this phone, so one is never shown twice.
  Set<String> get shownRings =>
      (_prefs.getStringList('shownRings') ?? const []).toSet();
  Future<void> markRingShown(String id) async {
    final list = [...shownRings, id];
    await _prefs.setStringList(
      'shownRings',
      list.length > 50 ? list.sublist(list.length - 50) : list,
    );
  }
}
