import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.status, this.message,
      {this.code, this.errors = const {}});

  /// 0 = could not reach the server.
  final int status;
  final String message;
  final String? code;
  final Map<String, List<String>> errors;

  bool get isNetwork => status == 0;

  /// Message plus field errors (422), ready to show to the user.
  String get fullMessage {
    if (errors.isEmpty) return message;
    return errors.values.expand((e) => e).join('\n');
  }

  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl = '';
  String? token;

  /// Called when the server says the token is no longer valid.
  void Function()? onUnauthorized;

  final http.Client _http = http.Client();

  Uri _uri(String path, Map<String, String>? query) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse('$base/$path');
    return (query == null || query.isEmpty)
        ? uri
        : uri.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) =>
      request('GET', path, query: query);

  Future<Map<String, dynamic>> post(String path, {Object? body}) =>
      request('POST', path, body: body);

  Future<Map<String, dynamic>> put(String path, {Object? body}) =>
      request('PUT', path, body: body);

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final req = http.Request(method, _uri(path, query));
    req.headers['Accept'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }

    http.Response res;
    try {
      final streamed = await _http.send(req).timeout(const Duration(seconds: 20));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(0, 'The server did not respond. Please try again.');
    } on http.ClientException {
      throw ApiException(0,
          'Cannot reach the server at $baseUrl. Check your internet / server address.');
    } on FormatException {
      throw ApiException(0, 'Invalid server address: $baseUrl');
    }

    Map<String, dynamic> json = {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) json = decoded;
      } catch (_) {
        // non-JSON body (e.g. an HTML error page)
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return json;

    final errors = <String, List<String>>{};
    final rawErrors = json['errors'];
    if (rawErrors is Map) {
      rawErrors.forEach((k, v) {
        errors[k.toString()] =
            v is List ? v.map((e) => e.toString()).toList() : [v.toString()];
      });
    }
    final ex = ApiException(
      res.statusCode,
      (json['message'] as String?) ?? 'Server error (${res.statusCode})',
      code: json['code'] as String?,
      errors: errors,
    );

    if (res.statusCode == 401 && ex.code == 'unauthenticated' && token != null) {
      onUnauthorized?.call();
    }
    throw ex;
  }
}
