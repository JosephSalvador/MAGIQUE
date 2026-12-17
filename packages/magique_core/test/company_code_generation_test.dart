import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  group('AppState.generateCompanyCode', () {
    test('extracts primary keyword and strips stop words', () {
      final state = AppState(initialLoggedIn: true);

      expect(
        state.generateCompanyCode('Magique Catering & Bakery Ltd'),
        'MQ-CATERI',
      );
      expect(
        state.generateCompanyCode('Zanzibar Beach Resort Co.'),
        'MQ-ZANZIB',
      );
    });

    test('resolves collisions using location tag then numeric suffix', () {
      final state = AppState(initialLoggedIn: true);

      // MQ-EVENTS already exists in default businessUnits
      expect(
        state.generateCompanyCode('Magique Events Arusha', location: 'Arusha'),
        'MQ-EVENTS-ARU',
      );
      expect(
        state.generateCompanyCode('Magique Events & Sound 2'),
        'MQ-EVENTS-2',
      );

      state.registerBusinessUnit(
        name: 'Magique Events & Sound 2',
        code: '',
        businessType: 'Events',
        officeLocation: 'Dar es Salaam',
      );
      expect(state.businessUnits.last.code, 'MQ-EVENTS-DAR');

      state.registerBusinessUnit(
        name: 'Magique Events & Sound 3',
        code: '',
        businessType: 'Events',
        officeLocation: '',
      );
      expect(state.businessUnits.last.code, 'MQ-EVENTS-2');

      expect(
        state.generateCompanyCode('Magique Events & Sound 4'),
        'MQ-EVENTS-3',
      );
    });

    test('falls back to MQ-UNIT when name has no alphanumeric characters', () {
      final state = AppState(initialLoggedIn: true);
      expect(state.generateCompanyCode('--- & ---'), 'MQ-UNIT');
    });

    test('registerBusinessUnit normalizes manual codes to uppercase', () {
      final state = AppState(initialLoggedIn: true);
      state.registerBusinessUnit(
        name: 'Custom Studio',
        code: '  vip-01 ',
        businessType: 'Creative',
        officeLocation: 'Masaki',
      );
      expect(state.businessUnits.last.code, 'VIP-01');
    });
  });
}
