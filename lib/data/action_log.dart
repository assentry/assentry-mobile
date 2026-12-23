import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth.dart';

/// What the person did in the app (each change that showed a success toast), kept on
/// this phone per account, newest first, so the Notifications page can list it next
/// to what Assentry sent them.
class ActionLog extends ChangeNotifier {
  ActionLog._();
  static final instance = ActionLog._();

  static const _max = 200;
  List<LoggedAction> _items = const [];
  String? _personId;

  List<LoggedAction> get items {
    _sync();
    return _items;
  }

  String? get _key {
    final id = Auth.instance.person?.id;
    return id == null ? null : 'actionLog:$id';
  }

  SharedPreferences? _prefs;

  /// Loads this account's log (call once at start; also reloads on a new account).
  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _personId = null;
    _sync();
  }

  void _sync() {
    final id = Auth.instance.person?.id;
    if (id == _personId) return;
    _personId = id;
    final raw = _key == null ? null : _prefs?.getStringList(_key!);
    _items = [
      for (final r in raw ?? const <String>[]) ?LoggedAction.tryParse(r),
    ];
  }

  /// Empties this account's log (tests start from nothing).
  @visibleForTesting
  void clear() {
    _items = const [];
    notifyListeners();
  }

  /// Records one change. Nothing is kept when no one is signed in.
  Future<void> add(String message, {DateTime? at}) async {
    _sync();
    final key = _key;
    if (key == null) return;
    _items = [
      LoggedAction(message, at ?? DateTime.now()),
      ..._items,
    ].take(_max).toList();
    notifyListeners();
    await (_prefs ??= await SharedPreferences.getInstance()).setStringList(
      key,
      [for (final a in _items) a.encode()],
    );
  }
}

@immutable
class LoggedAction {
  const LoggedAction(this.message, this.at);
  final String message;
  final DateTime at;

  String encode() => jsonEncode({'m': message, 't': at.toIso8601String()});

  static LoggedAction? tryParse(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return LoggedAction('${j['m']}', DateTime.parse('${j['t']}'));
    } catch (_) {
      return null;
    }
  }
}
