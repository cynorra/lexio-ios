import 'package:flutter/material.dart';

const accent = Color(0xFFF97316);
const heroTop = Color(0xFF1B3A73);
const heroEdge = Color(0xFF060D1C);

/// Colors that differ between light and dark, matching the Android resources.
class Palette extends ThemeExtension<Palette> {
  const Palette(this.background, this.card, this.border, this.text, this.text2, this.muted, this.green,
      this.red);
  final Color background, card, border, text, text2, muted, green, red;

  static const light = Palette(Color(0xFFF6F7FB), Color(0xFFFFFFFF), Color(0xFFE3E7F0), Color(0xFF0F172A),
      Color(0xFF475569), Color(0xFF64748B), Color(0xFF059669), Color(0xFFDC2626));
  static const dark = Palette(Color(0xFF0A0F1C), Color(0xFF131B2E), Color(0xFF222D47), Color(0xFFF1F5F9),
      Color(0xFFA3B0C7), Color(0xFF7C8AA5), Color(0xFF10B981), Color(0xFFEF4444));

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}

TextStyle serif(double size, {Color? color, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: 'Newsreader', fontSize: size, color: color, fontWeight: weight, height: 1.2);

ThemeData appTheme(bool dark) {
  final p = dark ? Palette.dark : Palette.light;
  final base = dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  return base.copyWith(
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light())
        .copyWith(primary: accent, secondary: accent, onPrimary: Colors.white, surface: p.card, onSurface: p.text),
    textTheme: base.textTheme.apply(fontFamily: 'Inter', bodyColor: p.text, displayColor: p.text),
    appBarTheme: AppBarTheme(
        backgroundColor: p.background, foregroundColor: p.text, surfaceTintColor: Colors.transparent),
    navigationBarTheme:
        NavigationBarThemeData(backgroundColor: p.card, indicatorColor: accent.withValues(alpha: 0.18)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 16))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: p.text,
            side: BorderSide(color: p.border),
            minimumSize: const Size.fromHeight(48))),
    dialogTheme: DialogThemeData(backgroundColor: p.card),
  );
}

/// The rounded card used across the screens.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.border, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final VoidCallback? onTap;
  final Color? border;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: context.palette.card,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: border ?? context.palette.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// Eyebrow, serif heading and an optional explanation.
class PageTitle extends StatelessWidget {
  const PageTitle(this.eyebrow, this.title, {this.subtitle, super.key});
  final String eyebrow, title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(eyebrow.toUpperCase(),
              style: const TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
          const SizedBox(height: 6),
          Text(title, style: serif(30)),
          if (subtitle != null)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(subtitle!, style: TextStyle(color: context.palette.text2))),
        ]),
      );
}

/// Loads once, shows a spinner, and offers a retry on failure or an empty result.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, required this.failed, required this.empty});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final String failed, empty;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _future = widget.load();

  void _retry() => setState(() {
        _future = widget.load();
      });

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: InkWell(
              onTap: _retry,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.palette.text2)),
                const SizedBox(height: 10),
                const Icon(Icons.refresh, color: accent),
              ])),
        ),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          }
          final data = snapshot.data;
          if (snapshot.hasError) return _message(widget.failed);
          if (data == null || (data is List && data.isEmpty)) return _message(widget.empty);
          return widget.builder(context, data);
        },
      );
}
