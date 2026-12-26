import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Base URL of the GudVib API, given at build time:
/// `flutter run --dart-define=API_BASE_URL=https://api.example.com`
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Returns null when no usable server is configured. Release builds only
/// accept HTTPS.
Uri? parseApiBaseUrl(String value, {bool release = kReleaseMode}) {
  if (value.isEmpty) return null;
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme == 'https') return uri;
  return uri.scheme == 'http' && !release ? uri : null;
}

final apiBaseUrlProvider = Provider<Uri?>(
  (ref) => parseApiBaseUrl(_apiBaseUrl),
);
