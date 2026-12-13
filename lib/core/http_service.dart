import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'errors.dart';
import 'models.dart';

class HttpResult {
  const HttpResult(this.status, this.body, this.headers, this.uri);
  final int status;
  final String body;
  final Map<String, String> headers;
  final Uri uri;
}

abstract interface class HttpService {
  Future<HttpResult> get(SourceConfig source, Uri uri);
}

class NativeHttpService implements HttpService {
  NativeHttpService({this.retries = 2, FlutterSecureStorage? secureStorage})
      : secureStorage = secureStorage ?? const FlutterSecureStorage();
  final int retries;
  final FlutterSecureStorage secureStorage;
  @override
  Future<HttpResult> get(SourceConfig source, Uri uri) async {
    Object? last;
    for (var attempt = 0; attempt <= retries; attempt++) {
      final client = HttpClient()
        ..connectionTimeout = Duration(milliseconds: source.timeoutMs)
        ..badCertificateCallback =
            source.verifyTls ? null : (_, __, ___) => true;
      try {
        var request = await client
            .getUrl(uri)
            .timeout(Duration(milliseconds: source.timeoutMs));
        request.followRedirects = true;
        request.maxRedirects = 3;
        final password = await secureStorage.read(
          key: 'source_password_${source.id}',
        );
        if (source.authKind == 'basic' &&
            source.username != null &&
            password != null) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Basic ${base64Encode(utf8.encode('${source.username}:$password'))}',
          );
        }
        var response = await request.close().timeout(
              Duration(milliseconds: source.timeoutMs),
            );
        if (response.statusCode == 401 &&
            source.authKind == 'digest' &&
            source.username != null &&
            password != null) {
          final challenge = response.headers.value(
            HttpHeaders.wwwAuthenticateHeader,
          );
          await response.drain<void>();
          if (challenge != null) {
            request = await client
                .getUrl(uri)
                .timeout(Duration(milliseconds: source.timeoutMs));
            request.headers.set(
              HttpHeaders.authorizationHeader,
              _digest(challenge, source.username!, password, uri),
            );
            response = await request.close().timeout(
                  Duration(milliseconds: source.timeoutMs),
                );
          }
        }
        final body = await response.transform(utf8.decoder).join();
        final headers = <String, String>{};
        response.headers.forEach((k, v) => headers[k] = v.join(','));
        if (response.statusCode == 401)
          throw const AuthRequired('Credentials required');
        if (response.statusCode >= 400)
          throw HttpFailure('HTTP ${response.statusCode}', response.statusCode);
        return HttpResult(
          response.statusCode,
          body,
          headers,
          response.redirects.isEmpty ? uri : response.redirects.last.location,
        );
      } on AuthRequired {
        rethrow;
      } on HttpFailure catch (e) {
        last = e;
        if (e.status < 500 || attempt == retries) rethrow;
      } on TimeoutException {
        last = const RequestTimeout('Source timed out');
      } on SocketException catch (e) {
        last = HttpFailure(e.message, 0);
      } finally {
        client.close(force: true);
      }
      await Future<void>.delayed(Duration(milliseconds: 300 * (1 << attempt)));
    }
    throw last is AppException ? last : const HttpFailure('Request failed', 0);
  }

  String _digest(String challenge, String username, String password, Uri uri) {
    final values = <String, String>{};
    for (final match in RegExp(
      r'(\w+)=(?:"([^"]*)"|([^, ]+))',
    ).allMatches(challenge)) {
      values[match.group(1)!] = match.group(2) ?? match.group(3)!;
    }
    final realm = values['realm'] ?? '',
        nonce = values['nonce'] ?? '',
        qop = (values['qop'] ?? 'auth').split(',').first.trim();
    const nc = '00000001', cnonce = '0a4f113b';
    final target = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    String hash(String value) => md5.convert(utf8.encode(value)).toString();
    final response = hash(
      '${hash('$username:$realm:$password')}:$nonce:$nc:$cnonce:$qop:${hash('GET:$target')}',
    );
    return 'Digest username="$username", realm="$realm", nonce="$nonce", uri="$target", response="$response", qop=$qop, nc=$nc, cnonce="$cnonce"${values['opaque'] == null ? '' : ', opaque="${values['opaque']}"'}';
  }
}

class PackageHttpService implements HttpService {
  PackageHttpService(this.client);
  final http.Client client;
  @override
  Future<HttpResult> get(SourceConfig source, Uri uri) async {
    try {
      final r = await client
          .get(uri)
          .timeout(Duration(milliseconds: source.timeoutMs));
      if (r.statusCode == 401) throw const AuthRequired('Credentials required');
      if (r.statusCode >= 400)
        throw HttpFailure('HTTP ${r.statusCode}', r.statusCode);
      return HttpResult(r.statusCode, r.body, r.headers, uri);
    } on TimeoutException {
      throw const RequestTimeout('Source timed out');
    }
  }
}
