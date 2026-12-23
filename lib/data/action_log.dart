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

  // ---- Read and cleared, for every row on the Notifications page ----

  static const _maxIds = 500;
  Set<String> _read = {};
  Set<String> _cleared = {};
  String? _stateFor;

  void _syncState() {
    final id = Auth.instance.person?.id;
    if (id == _stateFor) return;
    _stateFor = id;
    _read = (_prefs?.getStringList('notifRead:$id') ?? const []).toSet();
    _cleared = (_prefs?.getStringList('notifCleared:$id') ?? const []).toSet();
  }

  bool isRead(String rowId) {
    _syncState();
    return _read.contains(rowId);
  }

  bool isCleared(String rowId) {
    _syncState();
    return _cleared.contains(rowId);
  }

  Future<void> markRead(String rowId) async {
    _syncState();
    if (!_read.add(rowId)) return;
    notifyListeners();
    await _saveIds('notifRead', _read);
  }

  /// Takes a row off the page for good; one of the person's own actions is dropped.
  Future<void> clearRow(String rowId) async {
    _syncState();
    _cleared.add(rowId);
    final before = _items.length;
    _items = [
      for (final a in _items)
        if (a.id != rowId) a,
    ];
    notifyListeners();
    await _saveIds('notifCleared', _cleared);
    if (_items.length != before && _key != null) {
      await _prefs?.setStringList(_key!, [for (final a in _items) a.encode()]);
    }
  }

  /// Clears every row given (the page's Clear all).
  Future<void> clearAll(Iterable<String> rowIds) async {
    _syncState();
    final ids = rowIds.toSet();
    _cleared.addAll(ids);
    _items = [
      for (final a in _items)
        if (!ids.contains(a.id)) a,
    ];
    notifyListeners();
    await _saveIds('notifCleared', _cleared);
    if (_key != null) {
      await _prefs?.setStringList(_key!, [for (final a in _items) a.encode()]);
    }
  }

  Future<void> _saveIds(String name, Set<String> ids) async {
    final id = Auth.instance.person?.id;
    if (id == null) return;
    final list = ids.toList();
    await (_prefs ??= await SharedPreferences.getInstance()).setStringList(
      '$name:$id',
      list.length > _maxIds ? list.sublist(list.length - _maxIds) : list,
    );
  }

  /// Empties this account's log (tests start from nothing).
  @visibleForTesting
  void clear() {
    _items = const [];
    _read = {};
    _cleared = {};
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

  /// Its id on the Notifications page (for read and cleared).
  String get id => 'you:${at.microsecondsSinceEpoch}';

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
