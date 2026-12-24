import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/config.dart';
import 'auth.dart';
import 'models.dart';
import 'net.dart';

/// A failed request, with the API's own words (the same message the website shows).
class ApiError implements Exception {
  ApiError(this.message, this.status);
  final String message;
  final int status;

  /// What the service says when an answer arrives after the person's ten
  /// minutes were up. The ask is dead by then: the sign-in it was held for has
  /// stopped working, so answering would do nothing for the agent.
  static const expired = 'request expired';

  /// The message to put in front of a person. Most come through as the service
  /// wrote them; an ask that ran out is rewritten, because "request expired" on
  /// its own reads like a chance lost rather than one that comes round again.
  String get forPeople => message == expired
      ? 'Request expired. Your agent will ask again.'
      : message;

  @override
  String toString() => message;
}

/// The Assentry API: the same endpoints the website uses, plus the app's own
/// (staying signed in, the photo, this phone, and the reaching-you rules).
class Api {
  Api._();
  static final instance = Api._();

  Uri _uri(String path) => Uri.parse('${Config.apiBase}$path');

  Future<Map<String, String>> _headers({bool auth = true}) async {
    final h = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await Auth.instance.accessToken();
      if (token != null) h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    bool auth = true,
    bool retried = false,
  }) async {
    final http.Response res;
    try {
      final headers = await _headers(auth: auth);
      final encoded = body == null ? null : jsonEncode(body);
      res = await Net.send((c) {
        final uri = _uri(path);
        return switch (method) {
          'GET' => c.get(uri, headers: headers),
          'POST' => c.post(uri, headers: headers, body: encoded),
          'PUT' => c.put(uri, headers: headers, body: encoded),
          'PATCH' => c.patch(uri, headers: headers, body: encoded),
          'DELETE' => c.delete(uri, headers: headers, body: encoded),
          _ => throw ArgumentError(method),
        };
      });
    } on TimeoutException {
      throw ApiError(Config.noConnectionMessage, 0);
    } on SocketException {
      throw ApiError(Config.noConnectionMessage, 0);
    } on http.ClientException {
      throw ApiError(Config.noConnectionMessage, 0);
    }

    // The access token lapsed: renew it once and try again. If the session itself
    // has ended (signed out elsewhere), Auth signs this phone out.
    if (res.statusCode == 401 && auth && !retried && Auth.instance.signedIn) {
      if (await Auth.instance.renew(force: true)) {
        return _send(method, path, body: body, auth: auth, retried: true);
      }
    }

    dynamic data;
    try {
      data = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    } catch (_) {
      data = <String, dynamic>{};
    }
    if (res.statusCode >= 400) {
      final e = data is Map ? data['error'] : null;
      final message = e is String
          ? e
          : (e != null ? jsonEncode(e) : 'Request failed (${res.statusCode})');
      throw ApiError(message, res.statusCode);
    }
    return data;
  }

  Future<Map<String, dynamic>> get(String path) async =>
      Map<String, dynamic>.from(await _send('GET', path) as Map);
  Future<Map<String, dynamic>> post(String path, [Object? body]) async =>
      Map<String, dynamic>.from(
        await _send('POST', path, body: body ?? const {}) as Map,
      );
  Future<Map<String, dynamic>> put(String path, Object body) async =>
      Map<String, dynamic>.from(await _send('PUT', path, body: body) as Map);
  Future<Map<String, dynamic>> patch(String path, Object body) async =>
      Map<String, dynamic>.from(await _send('PATCH', path, body: body) as Map);
  Future<Map<String, dynamic>> del(String path) async =>
      Map<String, dynamic>.from(await _send('DELETE', path) as Map);
  Future<Map<String, dynamic>> delWith(String path, Object body) async =>
      Map<String, dynamic>.from(await _send('DELETE', path, body: body) as Map);

  /// Sign up and log in without a token (they make one).
  Future<Map<String, dynamic>> postOpen(String path, Object body) async =>
      Map<String, dynamic>.from(
        await _send('POST', path, body: body, auth: false) as Map,
      );

  static String enc(String s) => Uri.encodeComponent(s);

  // ---- The website's endpoints ----

  Future<List<Agent>> agents() async =>
      ((await get('/agents'))['agents'] as List)
          .map((e) => Agent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  Future<List<Grant>> grants() async =>
      ((await get('/grants'))['grants'] as List)
          .map((e) => Grant.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  Future<List<AuditLog>> logs() async => ((await get('/audit'))['logs'] as List)
      .map((e) => AuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();

  /// Everything logged against one permission, newest first.
  Future<List<AuditLog>> permissionHistory(String grantId) async =>
      ((await get('/audit?grantId=${enc(grantId)}'))['logs'] as List)
          .map((e) => AuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

  /// What Assentry sent the person (notifications, urgent alerts, rings, emails), newest first.
  /// Filtered here too, so a server that doesn't narrow it never shows the rest of
  /// the history as notifications.
  Future<List<AuditLog>> notifications() async =>
      ((await get('/audit?action=reached_you'))['logs'] as List)
          .map((e) => AuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((l) => l.action == 'reached_you')
          .toList();
  Future<Notices> notices() async => Notices.fromJson(await get('/me/notices'));
  Future<List<SignIn>> signIns() async =>
      ((await get('/me/sign-ins'))['signIns'] as List)
          .map((e) => SignIn.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  Future<Sites> sites() async => Sites.fromJson(await get('/me/sites'));
  Future<ProfileData> profile() async =>
      ProfileData.fromJson(await get('/me/profile'));
  Future<List<FieldDescription>> standardFields() async =>
      ((await _send('GET', '/fields', auth: false) as Map)['fields'] as List)
          .map(
            (e) =>
                FieldDescription.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();

  // ---- Files (profile details and the photo) ----

  /// Uploads bytes to the address the API gave, the same way the website does.
  Future<void> upload(Map<String, dynamic> target, Uint8List bytes) async {
    final headers = Map<String, String>.from(
      (target['headers'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {},
    );
    final res = await Net.send(
      (c) =>
          c.put(Uri.parse('${target['url']}'), headers: headers, body: bytes),
      timeout: const Duration(seconds: 90),
    );
    if (res.statusCode >= 300) {
      throw ApiError('Upload failed. Try again.', res.statusCode);
    }
  }

  /// A file's bytes (a profile detail's file, or the photo).
  Future<Uint8List> bytes(String path) async {
    final res = await Net.send(
      (c) async => c.get(_uri(path), headers: await _headers()),
    );
    if (res.statusCode == 401 && await Auth.instance.renew(force: true)) {
      final again = await Net.send(
        (c) async => c.get(_uri(path), headers: await _headers()),
      );
      if (again.statusCode >= 400) {
        throw ApiError('Couldn\'t load it.', again.statusCode);
      }
      return again.bodyBytes;
    }
    if (res.statusCode >= 400) {
      throw ApiError('Couldn\'t load it.', res.statusCode);
    }
    return res.bodyBytes;
  }

  // ---- The app's own ----

  Future<List<Ring>> rings() async =>
      ((await get('/me/rings'))['rings'] as List)
          .map((e) => Ring.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  Future<ReachSettings> reach() async =>
      ReachSettings.fromJson(await get('/me/reach'));
  Future<ReachSettings> setReach(Map<String, dynamic> changes) async =>
      ReachSettings.fromJson(await put('/me/reach', changes));
}
