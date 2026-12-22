import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

/// Every request goes through here.
///
/// The app keeps one connection open and reuses it, which is fast. After a few idle minutes the
/// server or the phone quietly closes it, and the next request on it fails at once even though the
/// internet is fine. So when a request fails like that, we open a fresh connection and try once more.
abstract final class Net {
  static http.Client _client = http.Client();

  /// Tests answer requests themselves (a MockClient), with no network.
  @visibleForTesting
  static set client(http.Client c) => _client = c;

  static Future<http.Response> send(
    Future<http.Response> Function(http.Client client) request, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      return await request(_client).timeout(timeout);
    } on TimeoutException {
      rethrow;
    } catch (e) {
      if (!_stale(e)) rethrow;
      _client.close();
      _client = http.Client();
      return request(_client).timeout(timeout);
    }
  }

  /// Errors that mean "this connection is gone", not "there is no internet".
  static bool _stale(Object e) =>
      e is SocketException ||
      e is HttpException ||
      e is http.ClientException ||
      e is HandshakeException;

  static http.Client get client => _client;
}
