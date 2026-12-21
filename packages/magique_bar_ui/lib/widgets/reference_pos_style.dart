import 'package:flutter/material.dart';

class ReferencePos {
  static const navy = Color(0xff0f172a),
      green = Color(0xff059669),
      blue = Color(0xff2563eb),
      amber = Color(0xffd97706),
      red = Color(0xffdc2626),
      muted = Color(0xff64748b),
      border = Color(0xffe2e8f0),
      background = Color(0xfff1f5f9);
  static ThemeData theme(BuildContext context) => ThemeData.light(useMaterial3: true).copyWith(
        brightness: Brightness.light,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
            seedColor: green,
            brightness: Brightness.light,
            primary: green,
            surface: Colors.white,
            onSurface: navy),
        textTheme: Theme.of(context)
            .textTheme
            .apply(bodyColor: navy, displayColor: navy),
        inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xffcbd5e1))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xffcbd5e1)))),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)))),
        cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
      );
  static Widget card(Widget child,
          {EdgeInsetsGeometry padding = EdgeInsets.zero,
          Color color = Colors.white}) =>
      Container(
          clipBehavior: Clip.antiAlias,
          padding: padding,
          decoration: BoxDecoration(
              color: color,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x0c0f172a),
                    blurRadius: 5,
                    offset: Offset(0, 2))
              ]),
          child: Material(color:Colors.transparent,child:child));
  static Widget badge(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, color: color, fontWeight: FontWeight.w800)));
  static Widget label(String value) => Text(value.toUpperCase(),
      style: const TextStyle(
          fontSize: 10,
          letterSpacing: .3,
          color: muted,
          fontWeight: FontWeight.w800));
  static Widget heading(String title, {Widget? trailing, bool dark = false}) =>
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
              color: dark ? navy : const Color(0xfff8fafc),
              border: const Border(bottom: BorderSide(color: border))),
          child: Row(children: [
            Expanded(
                child: Text(title,
                    style: TextStyle(
                        color: dark ? Colors.white : navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800))),
            if (trailing != null) trailing
          ]));
  static Widget tabs(
          List<String> labels, int selected, ValueChanged<int> onChanged,
          {bool dark = false}) =>
      LayoutBuilder(builder: (_, c) {
        final items = [
          for (var i = 0; i < labels.length; i++)
            Padding(
                padding: const EdgeInsets.all(4),
                child: TextButton(
                    style: TextButton.styleFrom(
                        backgroundColor: selected == i
                            ? (dark ? green : navy)
                            : (dark ? const Color(0xff1e293b) : background),
                        foregroundColor:
                            selected == i || dark ? Colors.white : muted,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10))),
                    onPressed: () => onChanged(i),
                    child: Text(labels[i],
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800))))
        ];
        return c.maxWidth < 650
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal, child: Row(children: items))
            : Row(children: [for (final item in items) Expanded(child: item)]);
      });
  static Widget metric(String title, String value,
          {Color color = navy, IconData? icon}) =>
      card(Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  label(title),
                  const SizedBox(height: 8),
                  Text(value,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: color))
                ])),
            if (icon != null)
              Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: color))
          ])));
  static Widget responsiveRow(List<Widget> children) => LayoutBuilder(
      builder: (_, c) => Wrap(spacing: 12, runSpacing: 12, children: [
            for (final child in children)
              SizedBox(
                  width: c.maxWidth < 650
                      ? (c.maxWidth - 12) / 2
                      : (c.maxWidth - 12 * (children.length - 1)) /
                          children.length,
                  child: child)
          ]));
}
