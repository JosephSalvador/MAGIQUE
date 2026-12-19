import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';

void main() {
  test('Offline PIN derivation matches the server Argon2id implementation', () {
    final salt = base64Encode(List<int>.generate(16, (i) => i));
    expect(base64Encode(deriveBarPinHash({'salt': salt, 'pin': '1234'})),
      'Ja/zhWs4aX7SVuH6zgZ4LmuAyJYCZVVlthcaH4EiulY=');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
