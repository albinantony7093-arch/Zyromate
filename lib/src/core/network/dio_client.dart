import 'dart:async';
import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:zyromate/src/data/services/storage_services/storage_services.dart';

import '../url.dart';

class DioClient {
  DioClient._();

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: Url.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  static final Dio refreshDio = Dio(
    BaseOptions(
      baseUrl: Url.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  static bool _isRefreshing = false;

  static final List<Future<void> Function(String token)> _retryQueue = [];

  static void init() {
    dio.interceptors.clear();

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          try {
            final token = await StorageService.getAccessToken();

            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }

            log("🌍 API -> ${options.method} URL: ${options.uri}");

            handler.next(options);
          } catch (e) {
            log("❌ REQUEST ERROR -> $e");

            handler.next(options);
          }
        },

        onResponse: (response, handler) {
          log("✅ API Response: ${response.statusCode}");

          handler.next(response);
        },

        onError: (DioException error, ErrorInterceptorHandler handler) async {
          final statusCode = error.response?.statusCode;

          log(
            "❌ ERROR -> "
            "${error.requestOptions.uri}",
          );

          log("❌ STATUS CODE -> $statusCode");

          log("❌ RESPONSE -> ${error.response?.data}");

          final isUnauthorized = statusCode == 401 || statusCode == 403;

          final requestPath = error.requestOptions.path;

          final isPublicApi =
              requestPath.contains('/auth/login') ||
              requestPath.contains('/auth/register') ||
              requestPath.contains('/auth/forgot-password') ||
              requestPath.contains('/auth/verify-otp');

          if (isUnauthorized && !isPublicApi) {
            final requestOptions = error.requestOptions;

            if (requestOptions.path.contains(Url.refresh)) {
              log("🚪 REFRESH TOKEN EXPIRED");

              await _logout();

              return handler.next(error);
            }

            try {
              if (_isRefreshing) {
                return _retryRequestAfterRefresh(requestOptions, handler);
              }

              _isRefreshing = true;

              final refreshed = await _handleTokenRefresh();

              _isRefreshing = false;

              if (refreshed) {
                final newToken = await StorageService.getAccessToken();

                if (newToken == null || newToken.isEmpty) {
                  await _logout();

                  return handler.next(error);
                }

                for (final callback in _retryQueue) {
                  await callback(newToken);
                }

                _retryQueue.clear();

                requestOptions.headers['Authorization'] = 'Bearer $newToken';

                final response = await dio.fetch(requestOptions);

                return handler.resolve(response);
              }

              _retryQueue.clear();

              await _logout();

              return handler.next(error);
            } catch (e) {
              log("💥 RETRY ERROR -> $e");

              _retryQueue.clear();

              await _logout();

              return handler.next(error);
            }
          }

          return handler.next(error);
        },
      ),
    );
  }

  static Future<bool> _handleTokenRefresh() async {
    try {
      final refreshToken = await StorageService.getRefreshToken();

      if (refreshToken == null || refreshToken.isEmpty) {
        log("⚠ refreshToken not found");

        return false;
      }

      log("🔄 Access Token expired - refreshing...");

      final response = await refreshDio.post(
        '${Url.baseUrl}/${Url.refresh}',
        data: {"refresh_token": refreshToken},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final accessToken = response.data['access_token'];

        final newRefreshToken = response.data['refresh_token'];

        if (accessToken == null || accessToken.toString().isEmpty) {
          log("❌ accessToken not found in refresh response");

          return false;
        }

        await StorageService.saveTokens(
          accessToken: accessToken,
          refreshToken: newRefreshToken ?? refreshToken,
        );

        return true;
      }

      log("❌ Refresh failed with status code: ${response.statusCode}");

      return false;
    } catch (e) {
      log("💥 REFRESH EXCEPTION -> $e");

      return false;
    }
  }

  static Future<void> _retryRequestAfterRefresh(
    RequestOptions requestOptions,
    ErrorInterceptorHandler handler,
  ) {
    final completer = Completer<void>();

    _retryQueue.add((String token) async {
      try {
        requestOptions.headers['Authorization'] = 'Bearer $token';

        final response = await dio.fetch(requestOptions);

        handler.resolve(response);

        if (!completer.isCompleted) {
          completer.complete();
        }
      } catch (e) {
        handler.reject(DioException(requestOptions: requestOptions, error: e));

        if (!completer.isCompleted) {
          completer.completeError(e);
        }
      }
    });

    return completer.future;
  }

  static Future<void> _logout() async {
    try {
      await StorageService.clear();
    } catch (e) {
      log("❌ logout error -> $e");
    }
  }
}
