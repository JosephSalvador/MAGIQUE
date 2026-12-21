import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Flutter keeps its platform control registered for hardware input. Suppress
// its visual keyboard whenever an editable field requests text entry.
class _PosInputControl with TextInputControl {
  @override
  void show() {
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    _nativeKeyboard(true);
  }
}

void _nativeKeyboard(bool active) {
  const MethodChannel('magique/pos_window')
      .invokeMethod<void>('setInAppKeyboardActive', active)
      .catchError((Object _) {});
}

/// A local touch keyboard for Windows terminals. Mobile uses the system IME.
class PosTouchKeyboard extends StatefulWidget {
  final Widget child;
  const PosTouchKeyboard({super.key, required this.child});
  @override
  State<PosTouchKeyboard> createState() => _PosTouchKeyboardState();
}

class _PosTouchKeyboardState extends State<PosTouchKeyboard> {
  EditableTextState? field;
  bool shift = false;
  bool symbols = false;
  final TextInputControl _inputControl = _PosInputControl();
  bool get enabled => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    if (enabled) {
      TextInput.setInputControl(_inputControl);
      FocusManager.instance.addListener(_focusChanged);
    }
  }

  void _focusChanged() {
    final context = FocusManager.instance.primaryFocus?.context;
    final next = context?.findAncestorStateOfType<EditableTextState>();
    final editable = next != null && !next.widget.readOnly ? next : null;
    if (!mounted || identical(field, editable)) return;
    _nativeKeyboard(editable != null);
    setState(() { field = editable; shift = false; symbols = false; });
    if (editable != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && editable.mounted && identical(field, editable)) {
          Scrollable.ensureVisible(editable.context, duration: Duration.zero, alignment: 0.65);
        }
      });
    }
  }

  @override
  void dispose() {
    if (enabled) {
      FocusManager.instance.removeListener(_focusChanged);
      TextInput.restorePlatformInputControl();
      _nativeKeyboard(false);
    }
    super.dispose();
  }

  bool get numeric => field?.widget.keyboardType == TextInputType.number ||
      field?.widget.keyboardType == TextInputType.phone ||
      field?.widget.keyboardType == const TextInputType.numberWithOptions(decimal: true) ||
      field?.widget.keyboardType == const TextInputType.numberWithOptions(signed: true) ||
      field?.widget.keyboardType == const TextInputType.numberWithOptions(decimal: true, signed: true);

  void _insert(String text, {bool delete = false}) {
    final target = field;
    if (target == null || !target.mounted) return;
    final value = target.widget.controller.value;
    var start = value.selection.isValid ? value.selection.start : value.text.length;
    final end = value.selection.isValid ? value.selection.end : value.text.length;
    if (delete && start == end && start > 0) {
      // Remove a whole Unicode character, including surrogate pairs.
      final prefix = value.text.substring(0, start);
      final last = prefix.runes.last;
      start -= last > 0xffff ? 2 : 1;
    }
    final replacement = delete ? '' : text;
    final updated = value.text.replaceRange(start, end, replacement);
    target.userUpdateTextEditingValue(TextEditingValue(text: updated,
      selection: TextSelection.collapsed(offset: start + replacement.length)), SelectionChangedCause.keyboard);
    if (shift && !delete) setState(() => shift = false);
  }

  void _done() {
    final target = field;
    if (target == null || !target.mounted) return;
    final action = target.widget.textInputAction ?? TextInputAction.done;
    if (action == TextInputAction.newline) { _insert('\n'); return; }
    target.performAction(action);
    if (identical(field, target)) FocusManager.instance.primaryFocus?.unfocus();
  }

  Widget _key(String label, VoidCallback onTap, {int flex = 1, bool accent = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(flex: flex, child: Padding(padding: const EdgeInsets.all(3),
      child: Material(color: accent ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9), child: InkWell(
          key: ValueKey('pos-key-$label'),
          borderRadius: BorderRadius.circular(9), canRequestFocus: false, onTap: onTap,
          child: Center(child: Text(label, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700,
            color: accent ? scheme.onPrimary : scheme.onSurface))),
        ))));
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled || field == null) return widget.child;
    final rows = numeric
      ? <List<String>>[['1', '2', '3', '⌫'], ['4', '5', '6', '-'], ['7', '8', '9', '.'], ['0', 'Done']]
      : symbols
        ? <List<String>>[['1','2','3','4','5','6','7','8','9','0'], ['@','#','\$','%','&','-','+','(',')'],
            ['!','"',"'",':',';','/','?','⌫'], ['ABC','Space',',','.','Done']]
        : <List<String>>[['q','w','e','r','t','y','u','i','o','p'], ['a','s','d','f','g','h','j','k','l'],
            ['⇧','z','x','c','v','b','n','m','⌫'], ['?123','Space',',','.','Done']];
    final height = (MediaQuery.sizeOf(context).height * .32).clamp(140.0, 240.0);
    return Column(children: [
      Expanded(child: widget.child),
      TextFieldTapRegion(child: ExcludeFocus(child: Material(elevation: 12, color: Theme.of(context).colorScheme.surfaceContainer,
        child: SizedBox(height: height, width: double.infinity, child: Column(children: [
          for (final row in rows) Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final key in row)
              _key(key == 'Space' ? 'Space' : shift && !symbols ? key.toUpperCase() : key, () {
                switch (key) {
                  case '': return;
                  case '⌫': _insert('', delete: true); return;
                  case '⇧': setState(() => shift = !shift); return;
                  case '?123': case 'ABC': setState(() { symbols = !symbols; shift = false; }); return;
                  case 'Done': _done(); return;
                  case 'Space': _insert(' '); return;
                  default: _insert(shift && !symbols ? key.toUpperCase() : key);
                }
              }, flex: key == 'Space' ? 4 : 1, accent: key == 'Done'),
          ])),
        ]))))),
    ]);
  }
}
