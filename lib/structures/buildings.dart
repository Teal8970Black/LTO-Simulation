import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class BuildingSprites {
  static Future<ui.Image> createApartment() async {
    const double w = 260;
    const double h = 380;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawRect(
      const Rect.fromLTWH(20, 20, w - 40, h - 20),
      Paint()..color = const Color(0xFF90A4AE),
    );
    canvas.drawRect(
      const Rect.fromLTWH(14, 12, w - 28, 16),
      Paint()..color = const Color(0xFF455A64),
    );

    for (int floor = 0; floor < 4; floor++) {
      for (int col = 0; col < 3; col++) {
        final double wx = 44 + col * 64.0;
        final double wy = 46 + floor * 68.0;
        final bool lit = (floor + col) % 3 == 0;
        canvas.drawRect(
          Rect.fromLTWH(wx, wy, 42, 44),
          Paint()
            ..color = lit ? const Color(0xFFFFF59D) : const Color(0xFF37474F),
        );
      }
    }

    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 24, h - 62, 48, 62),
      Paint()..color = const Color(0xFF263238),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  static Future<ui.Image> createHospital() async {
    const double w = 340;
    const double h = 340;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Clean white hospital facade
    canvas.drawRect(
      const Rect.fromLTWH(20, 40, w - 40, h - 40),
      Paint()..color = const Color(0xFFFAFAFA),
    );
    canvas.drawRect(
      const Rect.fromLTWH(14, 30, w - 28, 16),
      Paint()..color = const Color(0xFF0277BD),
    );

    // Red Cross emblem at the top
    final crossPaint = Paint()..color = const Color(0xFFD32F2F);
    canvas.drawRect(Rect.fromLTWH(w / 2 - 8, 54, 16, 44), crossPaint);
    canvas.drawRect(Rect.fromLTWH(w / 2 - 22, 68, 44, 16), crossPaint);

    // Hospital windows
    final winPaint = Paint()..color = const Color(0xFFB3E5FC);
    for (int floor = 0; floor < 3; floor++) {
      for (int col = 0; col < 4; col++) {
        canvas.drawRect(
          Rect.fromLTWH(44 + col * 68.0, 112 + floor * 56.0, 46, 36),
          winPaint,
        );
      }
    }

    // Emergency / Main entrance canopy
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 44, h - 58, 88, 58),
      Paint()..color = const Color(0xFF0288D1),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  static Future<ui.Image> createSchool() async {
    const double w = 360;
    const double h = 250;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Warm yellow-ochre school building
    canvas.drawRect(
      const Rect.fromLTWH(20, 60, w - 40, h - 60),
      Paint()..color = const Color(0xFFFFECB3),
    );

    // Sloped roof
    final roof = Path()
      ..moveTo(10, 60)
      ..lineTo(w / 2, 16)
      ..lineTo(w - 10, 60)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF5D4037));

    // Clock circle above entrance
    canvas.drawCircle(
      Offset(w / 2, 86),
      18,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(w / 2, 86),
      18,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Classroom windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    for (int col = 0; col < 4; col++) {
      if (col == 1 || col == 2) continue;
      canvas.drawRect(
        Rect.fromLTWH(44 + col * 76.0, 120, 52, 48),
        winPaint,
      );
    }

    // Double school doors
    canvas.drawRect(
      Rect.fromLTWH(w / 2 - 32, h - 75, 64, 75),
      Paint()..color = const Color(0xFF6D4C41),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  static Future<ui.Image> createHotel() async {
    const double w = 280;
    const double h = 420;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Sleek navy-slate hotel tower
    canvas.drawRect(
      const Rect.fromLTWH(22, 24, w - 44, h - 24),
      Paint()..color = const Color(0xFF37474F),
    );
    // Gold roof crown
    canvas.drawRect(
      const Rect.fromLTWH(16, 14, w - 32, 16),
      Paint()..color = const Color(0xFFFFB300),
    );

    // 5 floors of hotel windows
    for (int floor = 0; floor < 5; floor++) {
      for (int col = 0; col < 3; col++) {
        final bool lit = (floor + col).isEven;
        canvas.drawRect(
          Rect.fromLTWH(46 + col * 68.0, 48 + floor * 62.0, 44, 40),
          Paint()
            ..color = lit ? const Color(0xFFFFE082) : const Color(0xFF546E7A),
        );
      }
    }

    // Gold hotel entrance awning
    canvas.drawRect(
      Rect.fromLTWH(w / 2 - 42, h - 55, 84, 55),
      Paint()..color = const Color(0xFFFFA000),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }
}
