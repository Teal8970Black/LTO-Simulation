import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class HouseSprites {
  static Future<ui.Image> createClassicHouse() async {
    const double w = 240;
    const double h = 200;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Pitched red-terracotta roof
    final roofPath = Path()
      ..moveTo(10, 85)
      ..lineTo(w / 2, 12)
      ..lineTo(w - 10, 85)
      ..close();
    canvas.drawPath(roofPath, Paint()..color = const Color(0xFFC62828));
    canvas.drawPath(
      roofPath,
      Paint()
        ..color = const Color(0xFF8E0000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    // Cream house walls
    canvas.drawRect(
      const Rect.fromLTWH(28, 85, w - 56, h - 85),
      Paint()..color = const Color(0xFFFFF8E1),
    );
    canvas.drawRect(
      const Rect.fromLTWH(28, 85, w - 56, h - 85),
      Paint()
        ..color = const Color(0xFFBCAAA4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Front wooden door
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 18, 130, 36, 70),
      Paint()..color = const Color(0xFF6D4C41),
    );

    // Left & right windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    final framePaint = Paint()
      ..color = const Color(0xFF4E342E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final wx in [48.0, w - 88.0]) {
      const r = Rect.fromLTWH(0, 0, 40, 40);
      canvas.drawRect(r.shift(Offset(wx, 110)), winPaint);
      canvas.drawRect(r.shift(Offset(wx, 110)), framePaint);
    }

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  static Future<ui.Image> createTree() async {
    const double w = 140;
    const double h = 180;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 12, 105, 24, 75),
      Paint()..color = const Color(0xFF5D4037),
    );
    canvas.drawCircle(
      const Offset(w / 2, 78),
      52,
      Paint()..color = const Color(0xFF1B5E20),
    );
    canvas.drawCircle(
      const Offset(w / 2 - 18, 66),
      38,
      Paint()..color = const Color(0xFF2E7D32),
    );
    canvas.drawCircle(
      const Offset(w / 2 + 16, 62),
      36,
      Paint()..color = const Color(0xFF388E3C),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }
}
