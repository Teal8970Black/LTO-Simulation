import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class BuildingSprites {
  // 1. Apartment (Widened to 320x380 with 4 window columns)
  static Future<ui.Image> createApartment() async {
    const double w = 320;
    const double h = 380;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Main building body & roof trim
    canvas.drawRect(
      const Rect.fromLTWH(20, 20, w - 40, h - 20),
      Paint()..color = const Color(0xFF90A4AE),
    );
    canvas.drawRect(
      const Rect.fromLTWH(14, 12, w - 28, 16),
      Paint()..color = const Color(0xFF455A64),
    );

    // 4 floors x 4 columns of apartment windows
    for (int floor = 0; floor < 4; floor++) {
      for (int col = 0; col < 4; col++) {
        final double wx = 40 + col * 64.0;
        final double wy = 46 + floor * 66.0;
        final bool lit = (floor + col) % 3 == 0;
        canvas.drawRect(
          Rect.fromLTWH(wx, wy, 42, 42),
          Paint()
            ..color = lit ? const Color(0xFFFFF59D) : const Color(0xFF37474F),
        );
      }
    }

    // Entrance door
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 26, h - 62, 52, 62),
      Paint()..color = const Color(0xFF263238),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 2. Hospital (Wide medical center: 580x340 with 7 window columns)
  static Future<ui.Image> createHospital() async {
    const double w = 580;
    const double h = 340;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Main sprawling white hospital facade & blue roof trim
    canvas.drawRect(
      const Rect.fromLTWH(20, 40, w - 40, h - 40),
      Paint()..color = const Color(0xFFFAFAFA),
    );
    canvas.drawRect(
      const Rect.fromLTWH(14, 30, w - 28, 16),
      Paint()..color = const Color(0xFF0277BD),
    );

    // Subtle side wing accents so the wide building has depth
    final wingPaint = Paint()..color = const Color(0xFFECEFF1);
    canvas.drawRect(const Rect.fromLTWH(20, 46, 130, h - 46), wingPaint);
    canvas.drawRect(const Rect.fromLTWH(w - 150, 46, 130, h - 46), wingPaint);

    // Red Cross emblem centered at the top
    final crossPaint = Paint()..color = const Color(0xFFD32F2F);
    canvas.drawRect(Rect.fromLTWH(w / 2 - 10, 52, 20, 48), crossPaint);
    canvas.drawRect(Rect.fromLTWH(w / 2 - 24, 66, 48, 20), crossPaint);

    // 3 floors x 7 columns of hospital windows
    final winPaint = Paint()..color = const Color(0xFFB3E5FC);
    for (int floor = 0; floor < 3; floor++) {
      for (int col = 0; col < 7; col++) {
        canvas.drawRect(
          Rect.fromLTWH(44 + col * 73.0, 114 + floor * 54.0, 50, 36),
          winPaint,
        );
      }
    }

    // Wide Emergency / Ambulance Drop-off Canopy
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 80, h - 60, 160, 60),
      Paint()..color = const Color(0xFF0288D1),
    );
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 44, h - 44, 88, 44),
      Paint()..color = const Color(0xFFE1F5FE),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }


  // 3A. Large School Building (Multi-story apartment-like academic building: 340x390)
  static Future<ui.Image> createSchool() async {
    const double w = 340;
    const double h = 390;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Warm cream-ochre academic facade
    canvas.drawRect(
      const Rect.fromLTWH(20, 44, w - 40, h - 44),
      Paint()..color = const Color(0xFFFFECB3),
    );

    // Terracotta flat roof cornice
    canvas.drawRect(
      const Rect.fromLTWH(12, 34, w - 24, 14),
      Paint()..color = const Color(0xFF5D4037),
    );

    // Center clock pediment at the roofline
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 34, 8, 68, 36),
      Paint()..color = const Color(0xFFFFE082),
    );
    canvas.drawCircle(
      const Offset(w / 2, 26),
      14,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(w / 2, 26),
      14,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // 3 floors x 4 columns of classroom windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    for (int floor = 0; floor < 3; floor++) {
      for (int col = 0; col < 4; col++) {
        canvas.drawRect(
          Rect.fromLTWH(42 + col * 68.0, 68 + floor * 78.0, 46, 50),
          winPaint,
        );
      }
    }

    // Double school entrance doors
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 36, h - 72, 72, 72),
      Paint()..color = const Color(0xFF6D4C41),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 3B. Small Schoolhouse (Compact single-story version: 280x210)
  static Future<ui.Image> createSmallSchool() async {
    const double w = 280;
    const double h = 210;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Warm yellow-ochre schoolhouse walls
    canvas.drawRect(
      const Rect.fromLTWH(20, 54, w - 40, h - 54),
      Paint()..color = const Color(0xFFFFECB3),
    );

    // Sloped roof
    final roof = Path()
      ..moveTo(10, 54)
      ..lineTo(w / 2, 14)
      ..lineTo(w - 10, 54)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF5D4037));

    // Clock circle above entrance
    canvas.drawCircle(
      const Offset(w / 2, 78),
      15,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(w / 2, 78),
      15,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Two side classroom windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    canvas.drawRect(const Rect.fromLTWH(40, 108, 46, 42), winPaint);
    canvas.drawRect(const Rect.fromLTWH(w - 86, 108, 46, 42), winPaint);

    // Double wooden school doors
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 26, h - 64, 52, 64),
      Paint()..color = const Color(0xFF6D4C41),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 4. Hotel Building (Taller & wider luxury tower: 360x520)
  static Future<ui.Image> createHotel() async {
    const double w = 360;
    const double h = 520;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Sleek navy-slate high-rise tower
    canvas.drawRect(
      const Rect.fromLTWH(24, 32, w - 48, h - 32),
      Paint()..color = const Color(0xFF37474F),
    );

    // Decorative gold rooftop crown & spire
    canvas.drawRect(
      const Rect.fromLTWH(16, 20, w - 32, 18),
      Paint()..color = const Color(0xFFFFB300),
    );
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 48, 8, 96, 14),
      Paint()..color = const Color(0xFFFFCA28),
    );

    // 6 floors x 4 columns of illuminated hotel windows
    for (int floor = 0; floor < 6; floor++) {
      for (int col = 0; col < 4; col++) {
        final bool lit = (floor + col).isEven;
        canvas.drawRect(
          Rect.fromLTWH(48 + col * 72.0, 56 + floor * 64.0, 46, 42),
          Paint()
            ..color = lit ? const Color(0xFFFFE082) : const Color(0xFF546E7A),
        );
      }
    }

    // Grand gold hotel entrance awning & red carpet runner
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 54, h - 64, 108, 64),
      Paint()..color = const Color(0xFFFFA000),
    );
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 24, h - 46, 48, 46),
      Paint()..color = const Color(0xFFC62828),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }
}
