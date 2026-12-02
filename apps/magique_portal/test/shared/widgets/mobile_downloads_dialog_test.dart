import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_portal/shared/widgets/mobile_downloads_dialog.dart';

void main() {
  testWidgets('MobileDownloadsDialog displays all 3 companion apps, QR codes, and readiness badges', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final testCatalog = AppReleasesCatalog(
      environment: 'Staging',
      channel: 'staging',
      apps: const [
        AppReleaseItem(
          appId: 'magique-pos',
          name: 'Magique POS',
          subtitle: 'Hospitality Bar Counter, Cashier Settlement & BDS Queue',
          packageId: 'com.magiquegroup.pos',
          version: '2.1.0+7',
          sizeBytes: 29360128,
          sha256: 'deadbeef1234567890abcdef',
          downloadUrl: 'https://staging.api/api/v1/downloads/apk/magique-pos',
          webUrl: 'https://staging.magique-business-os.pages.dev',
          roles: ['Cashier / Bar Attendant'],
          available: true,
        ),
        AppReleaseItem(
          appId: 'magique-ops',
          name: 'Magique Field Ops',
          subtitle: 'QR Asset Dispatch & Return Check-In',
          packageId: 'com.magiquegroup.ops',
          version: '2.0.0',
          downloadUrl: 'https://staging.api/api/v1/downloads/apk/magique-ops',
          webUrl: 'https://staging.magique-business-os.pages.dev',
          roles: ['Technician'],
          available: false,
        ),
        AppReleaseItem(
          appId: 'magique-client',
          name: 'Magique Client',
          subtitle: 'Self-Service Bookings & Invoices',
          packageId: 'com.magiquegroup.client',
          version: '2.0.0',
          downloadUrl: 'https://staging.api/api/v1/downloads/apk/magique-client',
          webUrl: 'https://staging.magique-client-portal.pages.dev',
          roles: ['External Client'],
          available: true,
          sizeBytes: 22020096,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MobileDownloadsDialog(
            isSwahili: false,
            initialCatalog: testCatalog,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mobile Apps & Direct APK Hub'), findsOneWidget);
    expect(find.text('STAGING CHANNEL'), findsOneWidget);
    expect(find.text('Magique POS'), findsOneWidget);
    expect(find.text('Magique Field Ops'), findsOneWidget);
    expect(find.text('Magique Client'), findsOneWidget);
    expect(find.text('28.0 MB · READY'), findsOneWidget);
    expect(find.text('PENDING BUILD'), findsOneWidget);
    expect(find.text('Download APK'), findsNWidgets(3));
    expect(find.byType(QrMatrixWidget), findsNWidgets(3));
  });
}
