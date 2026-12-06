import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'graphql_client_interface.dart';

// E2E テスト時に --dart-define=GRAPHQL_URL=http://localhost:4001/graphql で上書き可能
const String _kGraphQLUrlOverride = String.fromEnvironment('GRAPHQL_URL');

class GraphQLHttpClient implements GraphQLClientInterface {
  final String _baseUrl;
  final http.Client? _httpClient;
  final Future<String?> Function()? _tokenGetter;

  GraphQLHttpClient({
    String? baseUrl,
    http.Client? client,
    Future<String?> Function()? authTokenGetter,
  }) : _baseUrl =
           baseUrl ??
           (_kGraphQLUrlOverride.isNotEmpty
               ? _kGraphQLUrlOverride
               : (Platform.isAndroid
                     ? 'http://10.0.2.2:4000/graphql'
                     : 'http://localhost:4000/graphql')),
       _httpClient = client,
       _tokenGetter = authTokenGetter;

  @override
  Future<Map<String, dynamic>> query({
    required String document,
    Map<String, dynamic>? variables,
  }) async {
    return _send(document: document, variables: variables);
  }

  @override
  Future<Map<String, dynamic>> mutate({
    required String document,
    Map<String, dynamic>? variables,
  }) async {
    return _send(document: document, variables: variables);
  }

  Future<Map<String, dynamic>> _send({
    required String document,
    Map<String, dynamic>? variables,
  }) async {
    final uri = Uri.parse(_baseUrl);
    final bodyJson = jsonEncode({'query': document, 'variables': ?variables});
    final bodyBytes = utf8.encode(bodyJson);

    // 認証トークンは HTTP 接続を開く前に取得する（Keychain アクセスと接続の競合を避けるため）
    final token = await _tokenGetter?.call();

    // Use dart:io HttpClient directly to avoid IOClient keep-alive issues on iOS
    final ioClient = HttpClient();
    ioClient.connectionTimeout = const Duration(seconds: 30);
    try {
      final ioRequest = await ioClient.postUrl(uri);
      ioRequest.persistentConnection = false;
      ioRequest.headers.set('Content-Type', 'application/json; charset=utf-8');
      ioRequest.headers.set('apollo-require-preflight', 'true');
      if (token != null) {
        ioRequest.headers.set('Authorization', 'Bearer $token');
      }
      ioRequest.headers.contentLength = bodyBytes.length;
      ioRequest.add(bodyBytes);

      final ioResponse = await ioRequest.close();
      final responseBody = await ioResponse.transform(utf8.decoder).join();

      if (ioResponse.statusCode != 200) {
        throw Exception('GraphQL request failed: ${ioResponse.statusCode}');
      }

      final body = jsonDecode(responseBody) as Map<String, dynamic>;
      if (body['errors'] != null) {
        final errors = body['errors'] as List<dynamic>;
        final first = errors.first as Map<String, dynamic>;
        final message = errors
            .map((e) => (e as Map<String, dynamic>)['message'])
            .join(', ');
        final code =
            (first['extensions'] as Map<String, dynamic>?)?['code'] as String?;
        throw GraphQLResponseException(message, code: code);
      }

      return body['data'] as Map<String, dynamic>? ?? {};
    } finally {
      ioClient.close(force: false);
    }
  }

  void dispose() => _httpClient?.close();
}

class GraphQLResponseException implements Exception {
  final String message;
  final String? code;

  const GraphQLResponseException(this.message, {this.code});

  @override
  String toString() => 'GraphQLResponseException: $message (code: $code)';
}
