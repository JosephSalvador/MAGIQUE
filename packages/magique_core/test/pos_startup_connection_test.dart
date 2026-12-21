import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:magique_core/core/services/pos_startup_connection.dart';
void main() {
  test('accepts only healthy Magique server and sends no credentials', () async {
    final client = MockClient((r) async {
      expect(r.url.path, '/health');
      expect(r.headers.containsKey('authorization'), false);
      return http.Response('{"status":"healthy","service":"Magique Business OS API"}', 200);
    });
    expect(await checkPosStartupServer('https://office:5443', client: client), isNull);
  });
  test('rejects unrelated or malformed successful responses', () async {
    for (final body in ['<html>proxy</html>', '{"status":"healthy"}']) {
      expect(await checkPosStartupServer('https://office', client: MockClient((_) async => http.Response(body, 200))), isNotNull);
    }
  });
  test('explains server and connection failures', () async {
    expect(await checkPosStartupServer('https://office', client: MockClient((_) async => http.Response('', 503))), contains('503'));
    expect(await checkPosStartupServer('https://office', client: MockClient((_) async => throw TimeoutException('test'))), contains('sekunde 8'));
    expect(await checkPosStartupServer('https://office', client: MockClient((_) async => throw http.ClientException('CERTIFICATE_VERIFY_FAILED'))), contains('Certificate'));
  });
}
