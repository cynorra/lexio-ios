import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'links.dart';
import 'strings.dart';

/// iPad (also used to run iPhone apps in review) needs an anchor for the share sheet.
Rect _anchor(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return Rect.fromLTWH(0, size.height / 2, size.width, 1);
}

Future<void> shareText(BuildContext context, String text) =>
    SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: _anchor(context)));

Future<void> invite(BuildContext context) => shareText(context, t('invite_text', [appStoreUrl]));

String emojiPattern(List<bool> answers) => answers.map((ok) => ok ? '🟩' : '🟥').join();

/// The result picture, with a text fallback.
Future<void> shareResult(BuildContext context, List<bool> answers, int streak) async {
  final correct = answers.where((a) => a).length;
  final text = t('share_result_text', [correct, answers.length, emojiPattern(answers), appStoreUrl]);
  final origin = _anchor(context);
  try {
    final png = await renderCard(answers, streak);
    await SharePlus.instance.share(ShareParams(
        text: text,
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: ['lexio_result.png'],
        sharePositionOrigin: origin));
  } catch (e) {
    await SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: origin));
  }
}

Future<dynamic> renderCard(List<bool> answers, int streak) async {
  const w = 1080.0, h = 1350.0;
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  c.drawRect(const Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), const [Color(0xFF1B3A73), Color(0xFF060D1C)]));
  c.drawCircle(const Offset(w * 0.85, h * 0.12), 420, Paint()..color = const Color(0x22F97316));
  c.drawCircle(const Offset(w * 0.1, h * 0.9), 380, Paint()..color = const Color(0x143B82F6));

  double write(String text, double x, double y, double size, Color color, {bool center = false}) {
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: 'Inter', fontSize: size, fontWeight: FontWeight.w700, color: color)),
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: w - 120);
    painter.paint(c, Offset(center ? x - painter.width / 2 : x, y));
    return painter.width;
  }

  final width = write('Lexio', 90, 100, 96, Colors.white);
  write('.', 90 + width, 100, 96, const Color(0xFFF97316));
  write(t('share_card_subtitle'), 90, 370, 48, const Color(0xFFFDBA74));
  final correct = answers.where((a) => a).length;
  write('$correct/${answers.length}', 80, 440, 300, Colors.white);

  final n = answers.isEmpty ? 1 : answers.length;
  final size = ((w - 180 - (n - 1) * 24) / n).clamp(0.0, 130.0);
  var x = 90.0;
  for (final ok in answers) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 840, size, size), const Radius.circular(28)),
        Paint()..color = ok ? const Color(0xFF10B981) : const Color(0xFFEF4444));
    x += size + 24;
  }
  if (streak > 0) write('🔥 ${t('result_streak', [streak])}', 90, 1020, 56, Colors.white);
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(90, 1160, w - 90, 1270), const Radius.circular(55)),
      Paint()..color = const Color(0xFFF97316));
  write('${t('share_card_cta')}  -  ${t('share_card_store')}', w / 2, 1186, 44, Colors.white, center: true);

  final image = await recorder.endRecording().toImage(w.toInt(), h.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
