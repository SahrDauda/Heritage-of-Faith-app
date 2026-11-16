import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException({required this.message, this.statusCode});

  factory ApiException.fromDioException(DioException dioException) {
    switch (dioException.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          message: 'Connection timed out. Please check your internet connection.',
        );
      case DioExceptionType.badResponse:
        final code = dioException.response?.statusCode;
        if (code == 404) {
          return const ApiException(message: 'The requested content could not be found.', statusCode: 404);
        }
        if (code != null && code >= 500) {
          return const ApiException(message: 'The server encountered an error. Please try again later.', statusCode: 500);
        }
        return ApiException(message: 'Unable to load content (Code $code).', statusCode: code);
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'No internet connection. Please verify your data or Wi-Fi.',
        );
      case DioExceptionType.cancel:
        return const ApiException(message: 'The request was cancelled.');
      default:
        return const ApiException(
          message: 'Something went wrong while connecting. Please try again.',
        );
    }
  }

  @override
  String toString() => message;
}

