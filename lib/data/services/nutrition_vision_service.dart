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
    this.timeout = const Duration(seconds: 25),
    this.connectivityProbe,
  });

  final Duration timeout;
  final Future<bool> Function()? connectivityProbe;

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

  String _resolveBaseUrl(String? customBackendBaseUrl) {
    final override = customBackendBaseUrl?.trim() ?? '';
    if (override.isNotEmpty) return override.replaceAll(RegExp(r'/+$'), '');
    if (kCompiledNutritionApiBaseUrl.trim().isNotEmpty) {
      return kCompiledNutritionApiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    return '';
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

    // Only enforce external DNS internet check when contacting non-loopback hosts.
    final isLocalHost =
        uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
    if (!isLocalHost) {
      final online = await hasInternetConnection();
      if (!online) {
        throw const OfflineConnectivityFailure(
          'No internet connection detected. Connect to Wi-Fi or mobile data to analyze food photos, or add items manually offline.',
        );
      }
    }

    _inFlightRequestKeys.add(requestId);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);

    try {
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.contentType = ContentType.json;
      req.headers.set('Accept', 'application/json');

      final body = jsonEncode({
        'requestId': requestId,
        'imageBase64': base64Encode(imageBytes),
        'mimeType': mimeType,
        'mealHint': mealHint.dbValue,
        'contextNote': contextNote.trim(),
      });
      req.add(utf8.encode(body));

      final res = await req.close().timeout(timeout);
      final rawText = await utf8.decodeStream(res).timeout(timeout);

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
        'Could not reach the nutrition analysis server. Verify internet access and backend availability.',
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
