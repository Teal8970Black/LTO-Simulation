import 'dart:math';
import 'package:flutter/material.dart';

class NoUTurnSignComponent {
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

  /// Draws a 2.5D projected LTO NO U-TURN prohibitory sign
  static void drawNoUTurnSign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double radius = max(7.0, 21.0 * scale);
    final double centerY = baseY - poleHeight + radius * 0.6;
    final Offset center = Offset(x, centerY);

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

    if (isFacingPlayer) {
      // White circular background
      canvas.drawCircle(center, radius, Paint()..color = Colors.white);

      // Black U-turn arrow inside
      if (scale > 0.2) {
        final double uW = radius * 0.36;
        final double uTop = centerY - radius * 0.32;
        final double uBot = centerY + radius * 0.38;

        final uPath = Path()
          ..moveTo(x + uW, uBot)
          ..lineTo(x + uW, uTop)
          ..arcToPoint(
            Offset(x - uW, uTop),
            radius: Radius.circular(uW),
            clockwise: false,
          )
          ..lineTo(x - uW, uBot - radius * 0.14);

        canvas.drawPath(
          uPath,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.5, 3.2 * scale)
            ..strokeCap = StrokeCap.round,
        );

        // Arrowhead pointing down on the left leg
        final arrowHead = Path()
          ..moveTo(x - uW, uBot + radius * 0.04)
          ..lineTo(x - uW - radius * 0.18, uBot - radius * 0.22)
          ..lineTo(x - uW + radius * 0.18, uBot - radius * 0.22)
          ..close();
        canvas.drawPath(arrowHead, Paint()..color = Colors.black);
      }

      // Red prohibitory outer ring + diagonal slash
      final redPaint = Paint()
        ..color = const Color(0xFFD32F2F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, 4.0 * scale);

      canvas.drawCircle(center, radius * 0.88, redPaint);

      final double slashOffset = radius * 0.62;
      canvas.drawLine(
        Offset(x - slashOffset, centerY - slashOffset),
        Offset(x + slashOffset, centerY + slashOffset),
        redPaint,
      );
    } else {
      // Rear metallic view
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = const Color(0xFF616161),
      );
    }
  }
}
