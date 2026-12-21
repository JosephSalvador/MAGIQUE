import 'dart:async';
import 'package:flutter/material.dart';

/// Paint a first frame before accessing platform storage. Never leave a hidden
/// native window when a platform initialization fails or stops responding.
class PosStartup extends StatefulWidget {
  final Future<void> Function() initialize;
  final Widget child;
  const PosStartup({super.key, required this.initialize, required this.child});
  @override
  State<PosStartup> createState() => _PosStartupState();
}

class _PosStartupState extends State<PosStartup> {
  bool ready = false, failed = false;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => failed = false);
    try {
      await widget.initialize().timeout(const Duration(seconds: 20));
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => ready
      ? widget.child
      : MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xff0f2038),
            body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('MAGIQUE POS',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              if (!failed)
                const CircularProgressIndicator()
              else
                const Icon(Icons.error_outline, color: Colors.orange, size: 40),
              const SizedBox(height: 20),
              Text(
                  failed
                      ? 'Imeshindwa kuanza. Data yako haijafutwa.\nUnable to start. Your data is preserved.'
                      : 'Inafungua POS… / Opening POS…',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white)),
              if (failed)
                Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: FilledButton(
                        onPressed: _start,
                        child: const Text('Jaribu tena / Retry'))),
            ])),
          ));
}
