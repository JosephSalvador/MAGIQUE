import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/localization/app_strings.dart';
import 'package:magique_business_os/core/state/app_state.dart';

void main() {
  group('Time-of-Day Dynamic Salutation Tests', () {
    final en = AppStrings.of(AppLanguage.english);
    final sw = AppStrings.of(AppLanguage.swahili);

    test('Morning salutation (00:00 - 11:59)', () {
      final morningTime = DateTime(2026, 11, 28, 9, 30);
      expect(en.greetingTimeOfDay('JOSEPH', now: morningTime), 'GOOD MORNING, JOSEPH');
      expect(sw.greetingTimeOfDay('JOSEPH', now: morningTime), 'HABARI ZA ASUBUHI, JOSEPH');
    });

    test('Afternoon salutation (12:00 - 16:59)', () {
      final afternoonTime = DateTime(2026, 11, 28, 14, 15);
      expect(en.greetingTimeOfDay('JOSEPH', now: afternoonTime), 'GOOD AFTERNOON, JOSEPH');
      expect(sw.greetingTimeOfDay('JOSEPH', now: afternoonTime), 'HABARI ZA MCHANA, JOSEPH');
    });

    test('Evening salutation (17:00 - 23:59)', () {
      final eveningTime = DateTime(2026, 11, 28, 17, 58); // Exactly current local time
      expect(en.greetingTimeOfDay('JOSEPH', now: eveningTime), 'GOOD EVENING, JOSEPH');
      expect(sw.greetingTimeOfDay('JOSEPH', now: eveningTime), 'HABARI ZA JIONI, JOSEPH');

      final lateEveningTime = DateTime(2026, 11, 28, 22, 00);
      expect(en.greetingTimeOfDay('JOSEPH', now: lateEveningTime), 'GOOD EVENING, JOSEPH');
      expect(sw.greetingTimeOfDay('JOSEPH', now: lateEveningTime), 'HABARI ZA JIONI, JOSEPH');
    });
  });
}
