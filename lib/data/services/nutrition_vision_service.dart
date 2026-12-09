import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

/// Compiled optional backend base URL (`--dart-define=IRONLOG_API_BASE_URL=https://...`).
/// Zero API keys or secret credentials exist anywhere in client code.
const String kCompiledNutritionApiBaseUrl = String.fromEnvironment(
  'IRONLOG_API_BASE_URL',
  defaultValue: '',
);

/// Abstraction enabling deterministic unit/widget testing alongside real
/// server-routed AI vision requests.
abstract interface class NutritionVisionClient {
  Future<bool> hasInternetConnection();

  Future<VisionAnalysisResult> analyzeFoodImage({
    required List<int> imageBytes,
    required String mimeType,
    required MealCategory mealHint,
    required String requestId,
    String? customBackendBaseUrl,
    String contextNote = '',
  });
}

/// Real backend-routed vision analysis service.
///
/// Offline-first invariant:
/// - Never initiates background requests or requires internet during app launch,
///   workouts, statistics, or manual food logging.
/// - Checks connectivity ONLY when the user explicitly triggers Food Photo Analysis.
/// - Sends ZERO third-party AI API keys from the mobile client.
class HttpNutritionVisionService implements NutritionVisionClient {
  HttpNutritionVisionService({
    this.timeout = const Duration(seconds: 85),
    this.connectivityProbe,
    this.httpClientFactory,
  });

  final Duration timeout;
  final Future<bool> Function()? connectivityProbe;
  final HttpClient Function()? httpClientFactory;

  final Set<String> _inFlightRequestKeys = <String>{};

  @override
  Future<bool> hasInternetConnection() async {
    if (connectivityProbe != null) {
      return connectivityProbe!();
    }
    try {
      final result = await InternetAddress.lookup(
        'example.com',
      ).timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static bool _isPrivateOrLocalHost(String host) {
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

  String _resolveBaseUrl(String? customBackendBaseUrl) {
    final raw = (customBackendBaseUrl?.trim().isNotEmpty == true)
        ? customBackendBaseUrl!.trim()
        : kCompiledNutritionApiBaseUrl.trim();
    if (raw.isEmpty) return '';
    var normalized = raw.replaceAll(RegExp(r'/+$'), '');
    normalized = normalized.replaceFirst(RegExp(r'/health$', caseSensitive: false), '');
    final lower = normalized.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      final hostPart = normalized.split('/').first.split(':').first;
      final scheme = _isPrivateOrLocalHost(hostPart) ? 'http://' : 'https://';
      normalized = '$scheme$normalized';
    } else if (lower.startsWith('http://')) {
      final parsed = Uri.tryParse(normalized);
      if (parsed != null && !_isPrivateOrLocalHost(parsed.host)) {
        // Cloud hosts such as Render redirect HTTP -> HTTPS with 307, which breaks POST if kept as http://
        if (parsed.host.toLowerCase().endsWith('.onrender.com') ||
            !parsed.hasPort) {
          normalized = parsed.replace(scheme: 'https').toString();
        }
      }
    }
    return normalized;
  }

  /// Checks `/health` directly so users can verify Wi-Fi/tunnel reachability
  /// and whether `GEMINI_API_KEY` is active on the server.
  Future<({bool ok, bool visionConfigured, String message})> checkServerHealth({
    String? customBackendBaseUrl,
  }) async {
    final baseUrl = _resolveBaseUrl(customBackendBaseUrl);
    if (baseUrl.isEmpty) {
      return (
        ok: false,
        visionConfigured: false,
        message: 'Enter a Backend Server URL (e.g. http://192.168.x.x:8787).',
      );
    }
    final uri = Uri.tryParse('$baseUrl/health');
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return (
        ok: false,
        visionConfigured: false,
        message: 'Invalid URL format. Include http:// or https:// and port.',
      );
    }

    final isLocalHost = _isPrivateOrLocalHost(uri.host);
    final connectTimeout = isLocalHost
        ? const Duration(seconds: 8)
        : const Duration(seconds: 20);
    final healthReadTimeout = isLocalHost
        ? const Duration(seconds: 10)
        : const Duration(seconds: 50);

    final client = (httpClientFactory ?? () => HttpClient())()
      ..connectionTimeout = connectTimeout;
    try {
      final req = await client.getUrl(uri).timeout(healthReadTimeout);
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(healthReadTimeout);
      final raw = await utf8.decodeStream(res).timeout(healthReadTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return (
          ok: false,
          visionConfigured: false,
          message: 'Server returned HTTP ${res.statusCode} on /health.',
        );
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final visionOk = decoded['visionConfigured'] == true;
        if (!visionOk) {
          return (
            ok: false,
            visionConfigured: false,
            message:
                'Server reached ($baseUrl), but visionConfigured=false. Check backend/.env GEMINI_API_KEY and restart the server.',
          );
        }
        return (
          ok: true,
          visionConfigured: true,
          message: 'Connected to $baseUrl — Gemini Vision is ready!',
        );
      }
      return (
        ok: false,
        visionConfigured: false,
        message: 'Unexpected response from $baseUrl/health.',
      );
    } on SocketException catch (e) {
      return (
        ok: false,
        visionConfigured: false,
        message: isLocalHost
            ? 'Cannot reach $baseUrl (${e.message}). Ensure server is running, phone & PC share Wi-Fi, and port 8787 is allowed in Windows Firewall.'
            : 'Cannot reach $baseUrl (${e.message}). Verify the hosted server URL and internet connection.',
      );
    } on TimeoutException {
      return (
        ok: false,
        visionConfigured: false,
        message: isLocalHost
            ? 'Timed out reaching $baseUrl. Check Windows Firewall on port 8787 or verify your PC IP.'
            : 'Timed out reaching $baseUrl. If hosted on Render free tier, wait ~30-50s for cold wake-up and tap Test again.',
      );
    } catch (e) {
      return (
        ok: false,
        visionConfigured: false,
        message: 'Connection check failed: $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<VisionAnalysisResult> analyzeFoodImage({
    required List<int> imageBytes,
    required String mimeType,
    required MealCategory mealHint,
    required String requestId,
    String? customBackendBaseUrl,
    String contextNote = '',
  }) async {
    if (imageBytes.isEmpty) {
      throw const ValidationFailure('Selected food image is empty.');
    }

    if (_inFlightRequestKeys.contains(requestId)) {
      throw const ValidationFailure(
        'This photo is already being analyzed. Please wait.',
      );
    }

    final baseUrl = _resolveBaseUrl(customBackendBaseUrl);
    if (baseUrl.isEmpty) {
      final online = await hasInternetConnection();
      if (!online) {
        throw const OfflineConnectivityFailure(
          'Internet connection is required for AI food photo analysis. You can continue logging foods manually offline.',
        );
      }
      throw const NetworkApiFailure(
        'Nutrition AI backend server URL is not configured. Open Nutrition Targets & Server Settings to connect your backend proxy, or use Manual Food Entry offline.',
      );
    }

    final uri = Uri.tryParse('$baseUrl/api/v1/nutrition/analyze-image');
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const ValidationFailure(
        'Invalid Nutrition backend URL. Enter a valid http:// or https:// address.',
      );
    }

    // Only enforce external DNS internet check when contacting public hosts.
    final isLocalHost = _isPrivateOrLocalHost(uri.host);
    if (!isLocalHost) {
      final online = await hasInternetConnection();
      if (!online) {
        throw const OfflineConnectivityFailure(
          'No internet connection detected. Connect to Wi-Fi or mobile data to analyze food photos, or add items manually offline.',
        );
      }
    }

    _inFlightRequestKeys.add(requestId);
    final client = (httpClientFactory ?? () => HttpClient())()
      ..connectionTimeout = isLocalHost
          ? const Duration(seconds: 10)
          : const Duration(seconds: 20);

    try {
      final encodedPayload = utf8.encode(
        jsonEncode({
          'requestId': requestId,
          'imageBase64': base64Encode(imageBytes),
          'mimeType': mimeType,
          'mealHint': mealHint.dbValue,
          'contextNote': contextNote.trim(),
        }),
      );

      var targetUri = uri;
      late HttpClientResponse res;
      late String rawText;
      for (var hop = 0; hop < 3; hop++) {
        final req = await client.postUrl(targetUri).timeout(timeout);
        req.followRedirects = false;
        req.headers.contentType = ContentType.json;
        req.headers.set('Accept', 'application/json');
        req.add(encodedPayload);

        res = await req.close().timeout(timeout);
        rawText = await utf8.decodeStream(res).timeout(timeout);

        if ((res.statusCode == 307 || res.statusCode == 308) && hop < 2) {
          final location = res.headers.value(HttpHeaders.locationHeader);
          final redirected = location != null ? targetUri.resolve(location) : null;
          if (redirected != null &&
              (redirected.scheme == 'https' || redirected.scheme == 'http')) {
            targetUri = redirected;
            continue;
          }
        }
        break;
      }

      Map<String, dynamic> jsonMap = const {};
      try {
        final decoded = jsonDecode(rawText);
        if (decoded is Map<String, dynamic>) {
          jsonMap = decoded;
        }
      } catch (_) {}

      if (res.statusCode < 200 || res.statusCode >= 300) {
        final serverMsg =
            (jsonMap['error'] as String?)?.trim().isNotEmpty == true
            ? jsonMap['error'] as String
            : 'Nutrition AI service returned HTTP ${res.statusCode}.';
        throw NetworkApiFailure(serverMsg);
      }

      return VisionAnalysisResult.fromJson(jsonMap, requestId: requestId);
    } on OfflineConnectivityFailure {
      rethrow;
    } on NetworkApiFailure {
      rethrow;
    } on TimeoutException catch (e) {
      throw NetworkApiFailure(
        'Food image analysis timed out. Please check your connection and try again.',
        cause: e,
      );
    } on SocketException catch (e) {
      throw OfflineConnectivityFailure(
        isLocalHost
            ? 'Could not reach nutrition analysis server at $baseUrl (${e.message}). Verify the backend is running on your PC, phone & PC are on the same Wi-Fi, and TCP port ${uri.port} is allowed in Windows Firewall.'
            : 'Could not reach nutrition analysis server at $baseUrl (${e.message}). Verify the hosted backend URL and internet connection.',
        cause: e,
      );
    } catch (e) {
      throw NetworkApiFailure(
        'Failed to analyze food photo: $e',
        cause: e,
      );
    } finally {
      _inFlightRequestKeys.remove(requestId);
      client.close(force: true);
    }
  }
}
