import 'dart:async';

import 'package:flutter/widgets.dart';

import 'api.dart';
import 'auth.dart';
import 'models.dart';

/// Everything the four tabs show, loaded from the API and kept fresh like the
/// website: read again when the app comes to the front, and checked every few
/// seconds while it's open (a newly connected agent or a site waiting on the
/// person shows up without anyone pulling to refresh).
class Store extends ChangeNotifier with WidgetsBindingObserver {
  Store._();
  static final instance = Store._();

  List<Agent>? agents;
  List<Grant>? grants;
  List<AuditLog>? logs;
  Notices notices = const Notices();

  /// Whether [notices] has come from the service yet. Until it has, an empty
  /// one means "not asked", not "nothing waiting".
  bool noticesKnown = false;
  List<SignIn>? signIns;
  Sites? sites;
  ProfileData? profile;
  List<FieldDescription>? standardFields;

  /// The last load failed for want of a connection: screens show the last copy and say so.
  bool offline = false;
  String? error;

  Timer? _timer;
  bool _started = false;

  /// Called with rings the system started, so the app can show its call screen.
  void Function(List<Ring> rings)? onRings;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    refreshAll();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _tick());
  }

  void stop() {
    _started = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
    agents = grants = null;
    logs = null;
    signIns = null;
    sites = null;
    profile = null;
    notices = const Notices();
    noticesKnown = false;
  }

  bool _foreground = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      refreshAll();
      Auth.instance.reload();
    }
  }

  Future<T?> _try<T>(Future<T> Function() f) async {
    try {
      final v = await f();
      offline = false;
      return v;
    } on ApiError catch (e) {
      if (e.status == 0) offline = true;
      error = e.message;
      return null;
    }
  }

  Future<void> refreshAll() async {
    if (!Auth.instance.signedIn) return;
    await Future.wait([
      refreshDashboard(),
      refreshActivity(),
      refreshProfile(),
      _try(() => Api.instance.standardFields())
          .then((f) => standardFields = f ?? standardFields),
    ]);
    notifyListeners();
  }

  /// Agents, permissions, activity and badges: what the website's dashboard loads.
  Future<void> refreshDashboard() async {
    final results = await Future.wait([
      _try(() => Api.instance.agents()),
      _try(() => Api.instance.grants()),
      _try(() => Api.instance.logs()),
      _try(() => Api.instance.notices()),
    ]);
    agents = (results[0] as List<Agent>?) ?? agents;
    grants = (results[1] as List<Grant>?) ?? grants;
    logs = (results[2] as List<AuditLog>?) ?? logs;
    notices = (results[3] as Notices?) ?? notices;
    noticesKnown = noticesKnown || results[3] != null;
    notifyListeners();
  }

  Future<void> refreshActivity() async {
    final results = await Future.wait([
      _try(() => Api.instance.signIns()),
      _try(() => Api.instance.sites()),
    ]);
    signIns = (results[0] as List<SignIn>?) ?? signIns;
    sites = (results[1] as Sites?) ?? sites;
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    profile = await _try(() => Api.instance.profile()) ?? profile;
    final fresh = await _try(() => Api.instance.notices());
    notices = fresh ?? notices;
    noticesKnown = noticesKnown || fresh != null;
    notifyListeners();
  }

  int _ticks = 0;
  Future<void> _tick() async {
    if (!_foreground || !Auth.instance.signedIn) return;
    _ticks++;
    final rings = await _try(() => Api.instance.rings());
    if (rings != null && rings.isNotEmpty) onRings?.call(rings);
    // Every 5 seconds, what people wait on: badges, a newly connected agent, a site waiting.
    final quick = await Future.wait([
      _try(() => Api.instance.notices()),
      _try(() => Api.instance.agents()),
      _try(() => Api.instance.sites()),
    ]);
    notices = (quick[0] as Notices?) ?? notices;
    noticesKnown = noticesKnown || quick[0] != null;
    agents = (quick[1] as List<Agent>?) ?? agents;
    sites = (quick[2] as Sites?) ?? sites;
    notifyListeners();
    // Every 30 seconds, everything else.
    if (_ticks % 6 == 0) {
      await Future.wait([
        refreshDashboard(),
        refreshActivity(),
        refreshProfile(),
      ]);
    }
  }

  // Derived numbers, as the website's Overview counts them.
  List<Agent> get activeAgents =>
      (agents ?? const []).where((a) => a.active).toList();
  List<Grant> get activeGrants =>
      (grants ?? const []).where((g) => g.active).toList();
  String labelOf(String key) =>
      standardFields?.where((f) => f.key == key).firstOrNull?.label ?? key;
}
