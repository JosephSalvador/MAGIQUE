import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:magique_core/core/services/desktop_pos_updater_io.dart';

void main() {
  test('isSemverNewer compares major.minor.patch numerically and ignores build suffix', () {
    expect(isSemverNewer('2.4.0', '2.3.3'), isTrue);
    expect(isSemverNewer('2.4.0+1', '2.4.0'), isFalse);
    expect(isSemverNewer('2.3.3', '2.4.0'), isFalse);
    expect(isSemverNewer('2.10.0', '2.4.0'), isTrue);
    expect(isSemverNewer('v2.4.1', '2.4.0'), isTrue);
  });

  test('checkOfficePosUpdate handles available newer, up-to-date, and unavailable', () async {
    final hash = sha256.convert(utf8.encode('fake-exe')).toString();

    final newerClient = MockClient((_) async => http.Response(
          jsonEncode({
            'available': true,
            'version': '2.4.1',
            'fileName': 'Magique-POS-Office-Setup-2.4.1.exe',
            'sizeBytes': 1024,
            'sha256': hash,
            'downloadUrl': '/api/v1/downloads/office-pos/installer',
          }),
          200,
        ));
    final info = await checkOfficePosUpdate(
      serverBaseUrl: 'https://DESKTOP-821UP4L:5443',
      currentVersion: '2.4.0',
      client: newerClient,
    );
    expect(info, isNotNull);
    expect(info!.version, '2.4.1');

    final sameVersion = await checkOfficePosUpdate(
      serverBaseUrl: 'https://DESKTOP-821UP4L:5443',
      currentVersion: '2.4.1',
      client: newerClient,
    );
    expect(sameVersion, isNull);

    final unavailableClient = MockClient((_) async => http.Response(
          jsonEncode({'available': false}),
          200,
        ));
    final none = await checkOfficePosUpdate(
      serverBaseUrl: 'https://DESKTOP-821UP4L:5443',
      currentVersion: '2.4.0',
      client: unavailableClient,
    );
    expect(none, isNull);
  });

  test('downloadAndVerifyOfficePosInstaller accepts valid SHA-256 and rejects mismatch', () async {
    final tmpDir = await Directory.systemTemp.createTemp('magique_upd_test_');
    addTearDown(() => tmpDir.delete(recursive: true));

    final bytes = utf8.encode('MZ-valid-installer-payload');
    final goodHash = sha256.convert(bytes).toString();
    final badHash = '0' * 64;

    final client = MockClient((_) async => http.Response.bytes(bytes, 200));

    final validFile = await downloadAndVerifyOfficePosInstaller(
      serverBaseUrl: 'https://DESKTOP-821UP4L:5443',
      update: OfficePosUpdateInfo(
        version: '2.4.1',
        fileName: 'Magique-POS-Office-Setup-2.4.1.exe',
        sizeBytes: bytes.length,
        sha256: goodHash,
        downloadUrl: '/api/v1/downloads/office-pos/installer',
      ),
      targetDir: tmpDir,
      client: client,
    );
    expect(await validFile.exists(), isTrue);
    expect(await validFile.readAsBytes(), equals(bytes));

    await expectLater(
      downloadAndVerifyOfficePosInstaller(
        serverBaseUrl: 'https://DESKTOP-821UP4L:5443',
        update: OfficePosUpdateInfo(
          version: '2.4.2',
          fileName: 'Magique-POS-Office-Setup-2.4.2.exe',
          sizeBytes: bytes.length,
          sha256: badHash,
          downloadUrl: '/api/v1/downloads/office-pos/installer',
        ),
        targetDir: tmpDir,
        client: client,
      ),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', 'SHA256_MISMATCH')),
    );
    expect(await File('${tmpDir.path}${Platform.pathSeparator}Magique-POS-Office-Setup-2.4.2.exe').exists(), isFalse);
    expect(await File('${tmpDir.path}${Platform.pathSeparator}Magique-POS-Office-Setup-2.4.2.exe.part').exists(), isFalse);
  });
}
