import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';

class PosVerticalScroll extends StatefulWidget {
  final Widget child;
  const PosVerticalScroll({super.key, required this.child});

  @override
  State<PosVerticalScroll> createState() => _PosVerticalScrollState();
}

class _PosVerticalScrollState extends State<PosVerticalScroll> {
  final controller = ScrollController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: const MaterialScrollBehavior().copyWith(dragDevices: const {
      PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad,
      PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus,
    }),
    child: Scrollbar(controller: controller, thumbVisibility: true,
      child: SingleChildScrollView(controller: controller,
        padding: const EdgeInsets.only(right: 12, bottom: 12), child: widget.child)),
  );
}
