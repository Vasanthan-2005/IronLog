import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Compile-time override passed via `--dart-define=IRONLOG_API_BASE_URL=https://...`
/// or `--dart-define-from-file=.env`.
/// Zero API keys or secret credentials may ever exist in client config.
const String kCompiledApiBaseUrl = String.fromEnvironment(
  'IRONLOG_API_BASE_URL',
  defaultValue: '',
);

/// Shared mobile configuration loader for public backend endpoints.
///
/// Resolution order:
/// 1. Explicit call-site override (`overrideBaseUrl`)
/// 2. In-app saved SQLite URL (`savedSettingsUrl`)
/// 3. Compile-time `--dart-define=IRONLOG_API_BASE_URL=...`
/// 4. Root `.env` asset bundled via `pubspec.yaml`
class AppEnvConfig {
  const AppEnvConfig._();

  static const String backendUrlEnvKey = 'IRONLOG_API_BASE_URL';
  static Future<Map<String, String>>? _cachedDotEnvFuture;

  /// Parses `.env` contents into key-value pairs cleanly.
  static Map<String, String> parseDotEnv(String content) {
    final result = <String, String>{};
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('export ')) {
        line = line.substring(7).trim();
      }
      final eqIdx = line.indexOf('=');
      if (eqIdx <= 0) continue;
      final key = line.substring(0, eqIdx).trim();
      if (key.isEmpty) continue;
      var value = line.substring(eqIdx + 1).trim();
      if ((value.startsWith('"') && value.endsWith('"') && value.length >= 2) ||
          (value.startsWith("'") && value.endsWith("'") && value.length >= 2)) {
        value = value.substring(1, value.length - 1);
      } else {
        final commentIdx = value.indexOf(' #');
        if (commentIdx >= 0) {
          value = value.substring(0, commentIdx).trim();
        }
      }
      result[key] = value;
    }
    return result;
  }

  /// Returns `true` when [host] refers to localhost or a private LAN address.
  static bool isPrivateOrLocalHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' ||
        h == '127.0.0.1' ||
        h == '10.0.2.2' ||
        h.endsWith('.local')) {
      return true;
    }
    if (h.startsWith('192.168.') || h.startsWith('10.')) {
      return true;
    }
    final m172 = RegExp(r'^172\.(\d+)\.').firstMatch(h);
    if (m172 != null) {
      final second = int.tryParse(m172.group(1)!) ?? 0;
      if (second >= 16 && second <= 31) return true;
    }
    return false;
  }

  /// Normalizes a user- or env-supplied URL (scheme, trailing slashes, Render HTTPS).
  static String normalizeBackendBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    var normalized = trimmed.replaceAll(RegExp(r'/+$'), '');
    normalized = normalized.replaceFirst(
      RegExp(r'/health$', caseSensitive: false),
      '',
    );
    final lower = normalized.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      final hostPart = normalized.split('/').first.split(':').first;
      final scheme = isPrivateOrLocalHost(hostPart) ? 'http://' : 'https://';
      normalized = '$scheme$normalized';
    } else if (lower.startsWith('http://')) {
      final parsed = Uri.tryParse(normalized);
      if (parsed != null && !isPrivateOrLocalHost(parsed.host)) {
        // Hosted origins such as Render redirect HTTP -> HTTPS with 307, which breaks POST bodies.
        if (parsed.host.toLowerCase().endsWith('.onrender.com') ||
            !parsed.hasPort) {
          normalized = parsed.replace(scheme: 'https').toString();
        }
      }
    }
    return normalized;
  }

  /// Loads key-value entries from `.env` (falling back to `.env.example` if `.env` is absent).
  static Future<Map<String, String>> loadDotEnvAsset({AssetBundle? bundle}) {
    if (bundle != null) {
      return _readDotEnvFromBundle(bundle);
    }
    return _cachedDotEnvFuture ??= _readDotEnvFromBundle(rootBundle);
  }

  static Future<Map<String, String>> _readDotEnvFromBundle(
    AssetBundle bundle,
  ) async {
    for (final assetKey in const ['.env', '.env.example']) {
      try {
        final raw = await bundle.loadString(assetKey);
        return parseDotEnv(raw);
      } catch (_) {
        // Ignore missing asset or uninitialized ServicesBinding in pure unit tests.
      }
    }
    return const <String, String>{};
  }

  /// Returns the normalized default URL configured via `--dart-define` or `.env`.
  static Future<String> resolveDefaultEnvBackendUrl({
    AssetBundle? bundle,
  }) async {
    if (kCompiledApiBaseUrl.trim().isNotEmpty) {
      return normalizeBackendBaseUrl(kCompiledApiBaseUrl);
    }
    final envMap = await loadDotEnvAsset(bundle: bundle);
    return normalizeBackendBaseUrl(envMap[backendUrlEnvKey] ?? '');
  }

  /// Resolves the active backend base URL using override -> saved settings -> env default.
  static Future<String> resolveBackendBaseUrl({
    String? overrideBaseUrl,
    String? savedSettingsUrl,
    AssetBundle? bundle,
  }) async {
    final overrideTrimmed = overrideBaseUrl?.trim() ?? '';
    if (overrideTrimmed.isNotEmpty) {
      return normalizeBackendBaseUrl(overrideTrimmed);
    }
    final savedTrimmed = savedSettingsUrl?.trim() ?? '';
    if (savedTrimmed.isNotEmpty) {
      return normalizeBackendBaseUrl(savedTrimmed);
    }
    return resolveDefaultEnvBackendUrl(bundle: bundle);
  }

  @visibleForTesting
  static void resetCacheForTesting() {
    _cachedDotEnvFuture = null;
  }
}
