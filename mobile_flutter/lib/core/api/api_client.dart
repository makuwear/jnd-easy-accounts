import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class ApiClient {
  static const Duration requestTimeout = Duration(seconds: 65);
  static const Duration transferTimeout = Duration(seconds: 75);

  String baseUrl;
  String? token;
  int? companyId;

  ApiClient({
    this.baseUrl = 'https://jnd-easy-accounts-api.onrender.com/api/v1',
    this.token,
    this.companyId,
  });

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'X-App-Version': '6.5.7',
    };
    if (jsonBody) headers['Content-Type'] = 'application/json';
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (companyId != null) {
      headers['X-Company-Id'] = companyId.toString();
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$cleanBase$cleanPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: query.map((k, v) => MapEntry(k, v?.toString() ?? ''))
        ..removeWhere((_, v) => v.isEmpty),
    );
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    return _guard(() async {
      final res = await http.get(_uri(path, query), headers: _headers()).timeout(requestTimeout);
      return _decode(res);
    });
  }

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) async {
    return _guard(() async {
      final res = await http
          .post(
            _uri(path),
            headers: _headers(),
            body: jsonEncode(body ?? {}),
          )
          .timeout(requestTimeout);
      return _decode(res);
    });
  }

  Future<Map<String, dynamic>> put(String path, [Map<String, dynamic>? body]) async {
    return _guard(() async {
      final res = await http
          .put(
            _uri(path),
            headers: _headers(),
            body: jsonEncode(body ?? {}),
          )
          .timeout(requestTimeout);
      return _decode(res);
    });
  }

  Future<Map<String, dynamic>> delete(String path) async {
    return _guard(() async {
      final res = await http.delete(_uri(path), headers: _headers()).timeout(requestTimeout);
      return _decode(res);
    });
  }

  Future<Map<String, dynamic>> uploadFile(String path, String field, File file) async {
    return _guard(() async {
      final req = http.MultipartRequest('POST', _uri(path));
      req.headers.addAll(_headers(jsonBody: false));
      req.files.add(await http.MultipartFile.fromPath(field, file.path));
      final streamed = await req.send().timeout(transferTimeout);
      final res = await http.Response.fromStream(streamed).timeout(transferTimeout);
      return _decode(res);
    });
  }

  Future<Map<String, dynamic>> uploadMultipart(
    String path,
    Map<String, String> fields, {
    File? file,
    String fileField = 'file',
  }) async {
    return _guard(() async {
      final req = http.MultipartRequest('POST', _uri(path));
      req.headers.addAll(_headers(jsonBody: false));
      req.fields.addAll(fields);
      if (file != null) {
        req.files.add(await http.MultipartFile.fromPath(fileField, file.path));
      }
      final streamed = await req.send().timeout(const Duration(seconds: 65));
      final res = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 65));
      return _decode(res);
    });
  }

  Future<List<int>> downloadBytes(String path, {Map<String, dynamic>? query}) async {
    return _guard(() async {
      final res = await http.get(_uri(path, query), headers: _headers(jsonBody: false)).timeout(transferTimeout);
      if (res.statusCode >= 400) {
        throw ApiException(res.statusCode, 'Download failed (${res.statusCode})');
      }
      return res.bodyBytes;
    });
  }

  Future<T> _guard<T>(Future<T> Function() fn) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        return await fn();
      } on ApiException catch (e) {
        if (attempt == 0 && (e.statusCode == 502 || e.statusCode == 503 || e.statusCode == 504)) {
          await Future.delayed(const Duration(seconds: 2));
          continue;
        }
        rethrow;
      } on SocketException {
        throw ApiException(0, 'No internet connection (Offline Mode)');
      } on TimeoutException {
        if (attempt == 0) {
          continue;
        }
        throw ApiException(408, 'Cloud server is waking up, please wait a moment');
      } on http.ClientException catch (e) {
        throw ApiException(0, 'Connection error: ${e.message}');
      }
    }
    throw ApiException(500, 'Request failed');
  }

  Map<String, dynamic> _decode(http.Response res) {
    final trimmed = res.body.trimLeft();
    if (trimmed.startsWith('<')) {
      throw ApiException(
        res.statusCode,
        'Cloud server is waking up or unavailable (${res.statusCode})',
      );
    }

    dynamic decoded;
    try {
      decoded = res.body.isEmpty ? {} : jsonDecode(res.body);
    } catch (_) {
      decoded = {'message': res.body};
    }
    if (res.statusCode >= 400) {
      String msg = 'Request failed (${res.statusCode})';
      if (decoded is Map) {
        if (decoded['message'] != null) {
          msg = decoded['message'].toString();
        } else if (decoded['errors'] is Map && (decoded['errors'] as Map).isNotEmpty) {
          final firstErr = (decoded['errors'] as Map).values.first;
          if (firstErr is List && firstErr.isNotEmpty) {
            msg = firstErr.first.toString();
          }
        }
      }
      throw ApiException(res.statusCode, msg);
    }
    return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
  }
}
