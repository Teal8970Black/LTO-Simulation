import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class ShopSprites {
  static Future<ui.Image> createCornerShop() async {
    const double w = 280;
    const double h = 190;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Main commercial facade
    canvas.drawRect(
      const Rect.fromLTWH(16, 20, w - 32, h - 20),
      Paint()..color = const Color(0xFFECEFF1),
    );
    // Roof parapet trim
    canvas.drawRect(
      const Rect.fromLTWH(10, 12, w - 20, 18),
      Paint()..color = const Color(0xFF37474F),
    );

    // Striped shop awning
    for (int i = 0; i < 8; i++) {
      canvas.drawRect(
        Rect.fromLTWH(16 + i * 31.0, 88, 31.0, 24),
        Paint()
          ..color =
              i.isEven ? const Color(0xFF1565C0) : const Color(0xFFFFFFFF),
      );
    }

    // Storefront glass windows & entrance
    canvas.drawRect(
      const Rect.fromLTWH(32, 118, 85, 55),
      Paint()..color = const Color(0xFF80DEEA),
    );
    canvas.drawRect(
      const Rect.fromLTWH(163, 118, 85, 55),
      Paint()..color = const Color(0xFF80DEEA),
    );
    canvas.drawRect(
      const Rect.fromLTWH(125, 118, 30, 72),
      Paint()..color = const Color(0xFF455A64),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }
}
