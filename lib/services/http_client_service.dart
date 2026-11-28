import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class HttpClientService {
  HttpClientService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, dynamic>> getJson(String url) async {
    final uri = Uri.parse(url);
    final response = await _client
        .get(
          uri,
          headers: const {
            'Accept': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 Chrome/126.0.0.0 Mobile Safari/537.36',
          },
        )
        .timeout(_timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpApiException(
        statusCode: response.statusCode,
        message: 'HTTP ${response.statusCode} khi tải dữ liệu',
        url: url,
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('Phản hồi API không đúng định dạng JSON Object');
  }

  void dispose() {
    _client.close();
  }
}

class HttpApiException implements Exception {
  const HttpApiException({
    required this.statusCode,
    required this.message,
    required this.url,
  });

  final int statusCode;
  final String message;
  final String url;

  @override
  String toString() => '$message ($statusCode)';
}
