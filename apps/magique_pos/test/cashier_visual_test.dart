import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/cashier_workspace.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../../../packages/magique_bar_ui/test/cashier_workspace_test.dart'
    show CashierServer;

void main() {
  testWidgets('cashier implemented overview and cashout visual review',
      (tester) async {
    await tester.runAsync(() async {
      final font = File(r'C:\Windows\Fonts\segoeui.ttf');
      if (await font.exists()) {
        final loader = FontLoader('CashierReview')
          ..addFont(
              Future.value(ByteData.sublistView(await font.readAsBytes())));
        await loader.load();
      }
      final icons = File(
          r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf');
      if (await icons.exists()) {
        final loader = FontLoader('MaterialIcons')
          ..addFont(
              Future.value(ByteData.sublistView(await icons.readAsBytes())));
        await loader.load();
      }
    });
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final server = CashierServer();
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true, fontFamily: 'CashierReview'),
        home: Scaffold(
            body: RepaintBoundary(
                key: const ValueKey('cashier-review'),
                child: ColoredBox(
                    color: const Color(0xfff4f3f6),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(14),
                      child: CashierWorkspace(
                          snapshot: BarWorkspaceSnapshot.fromJson(
                              {'businessUnitId': 'venue'}),
                          isSwahili: false,
                          onRefresh: () {},
                          onNotify: (_, {isError = false}) {},
                          request: server.request),
                    ))))));
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('cashier-review')));
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('../../output/qa/screenshots/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
    }

    expect(tester.takeException(), isNull);
    await tester.runAsync(() => capture('cashier-overview-implemented'));
    final tabs = [
      ('Waiter cashout', 'cashier-cashout-implemented'),
      ('Bills & receipts', 'cashier-bills-implemented'),
      ('Signed accounts', 'cashier-accounts-implemented'),
      ('Debt payments', 'cashier-debt-implemented'),
      ('Expenses', 'cashier-expenses-implemented'),
      ('My requests', 'cashier-requests-implemented'),
      ('Reports', 'cashier-reports-implemented'),
      ('Close / Settings', 'cashier-settings-implemented'),
    ];
    for (final (label, name) in tabs) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => capture(name));
    }
  });

  testWidgets('cashier Swahili visual review', (tester) async {
    await tester.runAsync(() async {
      final font = File(r'C:\Windows\Fonts\segoeui.ttf');
      if (await font.exists()) {
        final loader = FontLoader('CashierReview')
          ..addFont(
              Future.value(ByteData.sublistView(await font.readAsBytes())));
        await loader.load();
      }
      final icons = File(
          r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf');
      if (await icons.exists()) {
        final loader = FontLoader('MaterialIcons')
          ..addFont(
              Future.value(ByteData.sublistView(await icons.readAsBytes())));
        await loader.load();
      }
    });
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final server = CashierServer();
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true, fontFamily: 'CashierReview'),
        home: Scaffold(
            body: RepaintBoundary(
                key: const ValueKey('cashier-review-sw'),
                child: ColoredBox(
                    color: const Color(0xfff4f3f6),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(14),
                      child: CashierWorkspace(
                          snapshot: BarWorkspaceSnapshot.fromJson(
                              {'businessUnitId': 'venue'}),
                          isSwahili: true,
                          onRefresh: () {},
                          onNotify: (_, {isError = false}) {},
                          onPrinterSettings: () {},
                          onLock: () {},
                          onSignOut: () {},
                          onLanguage: () {},
                          request: server.request),
                    ))))));
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('cashier-review-sw')));
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('../../output/qa/screenshots/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
    }

    expect(tester.takeException(), isNull);
    await tester.runAsync(() => capture('cashier-sw-overview-implemented'));
    await tester.tap(find.text('Makabidhiano').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() => capture('cashier-sw-cashout-implemented'));
  });
}
