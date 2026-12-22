import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'models.dart';

/// Who is signed in. The app stays signed in: it keeps a long-lived refresh
/// token in the phone's secure storage and swaps it for a short access token
/// whenever it needs one (the API replaces the refresh token each time). It
/// only signs out when the person does, or when the session was ended
/// elsewhere (the account was deleted, or the password changed).
class Auth extends ChangeNotifier {
  Auth._();
  static final instance = Auth._();

  static const _store = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  static const _kRefresh = 'refresh';
  static const _kAccess = 'access';
  static const _kAccessUntil = 'accessUntil';
  static const _kPerson = 'person';

  Person? person;
  bool restored = false;
  String? _refresh;
  String? _access;
  DateTime? _accessUntil;

  /// Shown once on the log in screen after the session ended elsewhere.
  String? signedOutMessage;

  bool get signedIn => _refresh != null && person != null;

  /// Opens straight into the account from the saved copy, then checks in the background.
  Future<void> restore() async {
    try {
      _refresh = await _store.read(key: _kRefresh);
      _access = await _store.read(key: _kAccess);
      _accessUntil = DateTime.tryParse(
        await _store.read(key: _kAccessUntil) ?? '',
      );
      final saved = await _store.read(key: _kPerson);
      if (saved != null) {
        person = Person.fromJson(
          Map<String, dynamic>.from(jsonDecode(saved) as Map),
        );
      }
    } catch (_) {
      // A phone restored from a backup can't read the old keychain items: start signed out.
      await _clear();
    }
    if (_refresh == null) person = null;
    restored = true;
    notifyListeners();
    if (signedIn) unawaited(reload());
  }

  /// Reads the account again (name, email, photo).
  Future<void> reload() async {
    try {
      final me = await Api.instance.get('/auth/me');
      person = Person.fromJson(Map<String, dynamic>.from(me['user'] as Map));
      await _store.write(key: _kPerson, value: jsonEncode(person!.toJson()));
      notifyListeners();
    } catch (_) {
      // Offline: keep the saved copy. A real sign out arrives through renew().
    }
  }

  Future<Map<String, String?>> _device() async {
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isIOS) {
        return {'deviceName': (await info.iosInfo).name, 'platform': 'ios'};
      }
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        return {
          'deviceName': '${a.manufacturer} ${a.model}',
          'platform': 'android',
        };
      }
    } catch (_) {}
    return {'platform': Platform.isIOS ? 'ios' : 'android'};
  }

  Future<void> logIn({required String email, required String password}) async {
    final res = await Api.instance.postOpen('/auth/app/login', {
      'email': email,
      'password': password,
      ...await _device(),
    });
    await _accept(res);
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await Api.instance.postOpen('/auth/app/signup', {
      'email': email,
      'password': password,
      if (name.trim().isNotEmpty) 'name': name.trim(),
      ...await _device(),
    });
    await _accept(res);
  }

  Future<void> _accept(Map<String, dynamic> res) async {
    await _saveTokens(res);
    person = Person.fromJson(Map<String, dynamic>.from(res['user'] as Map));
    await _store.write(key: _kPerson, value: jsonEncode(person!.toJson()));
    signedOutMessage = null;
    notifyListeners();
  }

  Future<void> _saveTokens(Map<String, dynamic> res) async {
    _refresh = res['refreshToken'] as String;
    _access = res['token'] as String;
    _accessUntil = DateTime.now().add(
      Duration(seconds: ((res['expiresIn'] as num?)?.toInt() ?? 3600) - 60),
    );
    await _store.write(key: _kRefresh, value: _refresh);
    await _store.write(key: _kAccess, value: _access);
    await _store.write(
      key: _kAccessUntil,
      value: _accessUntil!.toIso8601String(),
    );
  }

  /// A current access token, renewed first if it's about to lapse.
  Future<String?> accessToken() async {
    if (_refresh == null) return null;
    if (_access == null ||
        _accessUntil == null ||
        DateTime.now().isAfter(_accessUntil!)) {
      await renew();
    }
    return _access;
  }

  Future<bool>? _renewing;

  /// Swaps the refresh token for new tokens. One at a time: callers share a renewal in flight.
  Future<bool> renew({bool force = false}) {
    if (!force &&
        _access != null &&
        _accessUntil != null &&
        DateTime.now().isBefore(_accessUntil!)) {
      return Future.value(true);
    }
    return _renewing ??= _doRenew().whenComplete(() => _renewing = null);
  }

  Future<bool> _doRenew() async {
    final refresh = _refresh;
    if (refresh == null) return false;
    try {
      final res = await Api.instance.postOpen('/auth/app/refresh', {
        'refreshToken': refresh,
      });
      await _saveTokens(res);
      return true;
    } on ApiError catch (e) {
      // 401: this session has ended (signed out everywhere, or another phone used its token).
      if (e.status == 401) await _endedElsewhere();
      return false;
    }
  }

  Future<void> _endedElsewhere() async {
    signedOutMessage = 'You were signed out. Please log in again.';
    await _clear();
    notifyListeners();
  }

  /// Signs this phone out; it stops being reached at once.
  Future<void> signOut() async {
    try {
      await Api.instance.post('/auth/app/logout');
    } catch (_) {}
    await _clear();
    notifyListeners();
  }

  /// Deletes the account (the API asks for the password), then signs this phone out.
  Future<void> deleteAccount(String password) async {
    await Api.instance.delWith('/me', {'password': password});
    await _clear();
    notifyListeners();
  }

  void setAvatar(String? avatar) {
    if (person == null) return;
    person = person!.withAvatar(avatar);
    unawaited(_store.write(key: _kPerson, value: jsonEncode(person!.toJson())));
    notifyListeners();
  }

  Future<void> _clear() async {
    _refresh = null;
    _access = null;
    _accessUntil = null;
    person = null;
    await _store.deleteAll();
  }
}
