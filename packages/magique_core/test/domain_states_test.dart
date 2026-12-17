import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  group('magique_core domain slices and formatters', () {
    test('formatTzs formats standard and compact amounts', () {
      expect(formatTzs(150000), 'TZS 150,000');
      expect(formatTzs(2500000, compact: true), 'TZS 2.5M');
      expect(formatTzs(45000, compact: true), 'TZS 45K');
    });

    test('AuthSessionSlice enforces companion app role allowlists', () {
      final root = AppState(initialLoggedIn: true);
      final slice = AuthSessionSlice(root);
      addTearDown(slice.dispose);

      // Default ManagingDirector can access portal, pos, ops, but never external client app
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.portal), isTrue);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.pos), isTrue);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.ops), isTrue);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.client), isFalse);

      root.switchRole(UserRole.waiterFloorStaff);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.pos), isTrue);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.ops), isFalse);

      root.switchRole(UserRole.assetStoreKeeper);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.ops), isTrue);
      expect(slice.isRoleAllowedForApp(MagiqueAppTarget.pos), isFalse);
    });

    test('ClientPortalSlice tracks loading, client-scoped invoices, and bilingual error keys', () {
      final clientSlice = ClientPortalSlice();
      addTearDown(clientSlice.dispose);

      expect(clientSlice.isLoading, isFalse);
      clientSlice.setLoading(true);
      expect(clientSlice.isLoading, isTrue);

      clientSlice.setData(invoices: const []);
      expect(clientSlice.isLoading, isFalse);
      expect(clientSlice.invoices, isEmpty);
      expect(clientSlice.error, isNull);
      expect(clientSlice.errorKey, isNull);

      clientSlice.setData(
        error: 'Sync failed',
        errorKey: ClientPortalErrorKey.syncFailed,
      );
      expect(clientSlice.localizedError(AppLanguage.english), 'Sync failed');
      expect(clientSlice.localizedError(AppLanguage.swahili), 'Imeshindwa kupakia taarifa');

      clientSlice.setData(
        error: 'Network error',
        errorKey: ClientPortalErrorKey.networkError,
      );
      expect(clientSlice.localizedError(AppLanguage.english), 'Network error');
      expect(clientSlice.localizedError(AppLanguage.swahili), 'Tatizo la mtandao');
    });
  });
}
