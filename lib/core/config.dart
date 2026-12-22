import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, TargetPlatform;

import 'dev_host.dart';

/// Where the app finds things, and what the product is called.
///
/// The app reads everything from the Assentry API, the same one the website
/// uses, so the app and the website always show the same thing.
///
/// Builds talk to the live API. To use the API on this computer (`npm run local`
/// in the assentry repo), run with
///   flutter run --dart-define=LOCAL=true
/// For any other server pass --dart-define=BACKEND_URL=... --dart-define=SITE_URL=...
abstract final class Config {
  static const appName = 'Assentry';
  static const tagline = 'open source delegated sign-in for AI agents';
  static const contactEmail = 'info@assentry.io';
  static const sourceUrl = 'https://github.com/assentry/assentry';

  static const _server = 'https://api.assentry.io';
  static const _site = 'https://assentry.io';

  static const _backendFromBuild = String.fromEnvironment('BACKEND_URL');
  static const _siteFromBuild = String.fromEnvironment('SITE_URL');
  static const _local = bool.fromEnvironment('LOCAL');

  /// The API on this computer. 10.0.2.2 is this computer as seen from the Android emulator.
  static String get _devHost {
    if (defaultTargetPlatform == TargetPlatform.android && onEmulator) {
      return '10.0.2.2';
    }
    if (Platform.isIOS && onEmulator) return 'localhost';
    return devMacHost;
  }

  /// Set at start-up: true on the iPhone simulator or an Android emulator.
  static bool onEmulator = false;

  static String _clean(String url) => url.replaceAll(RegExp(r'/+$'), '');

  static String get apiBase => _clean(
    _backendFromBuild.isNotEmpty
        ? _backendFromBuild
        : (_local ? 'http://$_devHost:4000' : _server),
  );

  static String get siteUrl => _clean(
    _siteFromBuild.isNotEmpty
        ? _siteFromBuild
        : (_local ? 'http://$_devHost:3000' : _site),
  );

  /// The address a person's AI connects to (not a secret).
  static String get mcpUrl => '$apiBase/mcp';

  static String web(String path) => '$siteUrl$path';

  static bool get isLocal => _local;

  /// What people see when the API can't be reached. Debug builds also say which address was tried.
  static String get noConnectionMessage {
    const plain = 'No connection. Check your internet and try again.';
    if (!kDebugMode) return plain;
    return '$plain (Tried $apiBase. On a phone, allow Local Network for Assentry in Settings.)';
  }
}
