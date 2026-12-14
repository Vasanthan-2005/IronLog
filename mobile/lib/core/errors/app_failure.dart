import 'package:flutter/foundation.dart';

/// Typed base failure for predictable domain and persistence error handling.
@immutable
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(super.message, {super.cause});
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.cause});
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure(super.message, {super.cause});
}

final class BackupFailure extends AppFailure {
  const BackupFailure(super.message, {super.cause});
}

final class MediaFailure extends AppFailure {
  const MediaFailure(super.message, {super.cause});
}

final class OfflineConnectivityFailure extends AppFailure {
  const OfflineConnectivityFailure(super.message, {super.cause});
}

final class NetworkApiFailure extends AppFailure {
  const NetworkApiFailure(super.message, {super.cause});
}
