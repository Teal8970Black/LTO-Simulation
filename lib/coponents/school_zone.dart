import 'dart:math';
import 'package:flutter/material.dart';

class SchoolZoneSignComponent {
  /// Returns true when the player is approaching the front face of the sign
  static bool isPointingAtPlayer({
    required double signX,
    required double signY,
    required double facingAngle,
    required double playerX,
    required double playerY,
  }) {
    final double toPlayerX = playerX - signX;
    final double toPlayerY = playerY - signY;
    return (toPlayerX * cos(facingAngle) + toPlayerY * sin(facingAngle)) > 0;
  }

  /// Draws a 2.5D projected LTO Yellow Diamond SCHOOL ZONE warning sign
  static void drawSchoolZoneSign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double radius = max(8.0, 23.0 * scale);
    final double centerY = baseY - poleHeight + radius * 0.65;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: radius * 1.5,
        height: max(2.0, 5.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Steel post
    canvas.drawRect(
      Rect.fromLTWH(x - poleWidth / 2, centerY, poleWidth, baseY - centerY),
      Paint()..color = const Color(0xFF757575),
    );

    // Diamond path
    final Path diamond = Path()
      ..moveTo(x, centerY - radius)
      ..lineTo(x + radius, centerY)
      ..lineTo(x, centerY + radius)
      ..lineTo(x - radius, centerY)
      ..close();

    if (isFacingPlayer) {
      // LTO Warning Yellow fill + black border
      canvas.drawPath(diamond, Paint()..color = const Color(0xFFFFD600));
      canvas.drawPath(
        diamond,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, 2.2 * scale),
      );

      // Two student figures walking together
      if (scale > 0.2) {
        final figPaint = Paint()..color = Colors.black;
        final strokePaint = Paint()
          ..color = Colors.black
          ..strokeWidth = max(1.2, 2.4 * scale)
          ..strokeCap = StrokeCap.round;

        // Taller student (left)
        final double x1 = x - radius * 0.18;
        final double headY1 = centerY - radius * 0.32;
        canvas.drawCircle(Offset(x1, headY1), radius * 0.11, figPaint);
        canvas.drawLine(
          Offset(x1, headY1 + radius * 0.11),
          Offset(x1, centerY + radius * 0.14),
          strokePaint,
        );
        // Legs & arm
        canvas.drawLine(
          Offset(x1, centerY + radius * 0.14),
          Offset(x1 - radius * 0.13, centerY + radius * 0.42),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x1, centerY + radius * 0.14),
          Offset(x1 + radius * 0.12, centerY + radius * 0.42),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x1, headY1 + radius * 0.22),
          Offset(x1 + radius * 0.18, headY1 + radius * 0.30),
          strokePaint,
        );

        // Smaller student (right)
        final double x2 = x + radius * 0.18;
        final double headY2 = centerY - radius * 0.20;
        canvas.drawCircle(Offset(x2, headY2), radius * 0.095, figPaint);
        canvas.drawLine(
          Offset(x2, headY2 + radius * 0.095),
          Offset(x2, centerY + radius * 0.18),
          strokePaint,
        );
        // Legs & arm
        canvas.drawLine(
          Offset(x2, centerY + radius * 0.18),
          Offset(x2 - radius * 0.10, centerY + radius * 0.42),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x2, centerY + radius * 0.18),
          Offset(x2 + radius * 0.12, centerY + radius * 0.42),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x2, headY2 + radius * 0.18),
          Offset(x2 - radius * 0.16, headY2 + radius * 0.20),
          strokePaint,
        );
      }
    } else {
      // Rear metallic view
      canvas.drawPath(diamond, Paint()..color = const Color(0xFF616161));
    }
  }
}
