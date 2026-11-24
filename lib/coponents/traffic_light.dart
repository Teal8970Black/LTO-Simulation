import 'dart:math';
import 'package:flutter/material.dart';

enum LightColor { green, yellow, red }

class TrafficLightSystem {
  /// Returns the active light state based on the global signal timer
  static LightColor getActiveSignal(
    double signalTimer, {
    required bool isHorizontalRoad,
  }) {
    final double t = signalTimer % 18.0;
    if (isHorizontalRoad) {
      if (t < 7.0) return LightColor.green;
      if (t < 9.0) return LightColor.yellow;
      return LightColor.red;
    } else {
      if (t < 9.0) return LightColor.red;
      if (t < 16.0) return LightColor.green;
      return LightColor.yellow;
    }
  }

  /// Ready for LTO violation alerts: returns true if a car crosses a crosswalk on Red
  static bool isRedLightViolation({
    required double signalTimer,
    required bool isHorizontalRoad,
    required double carSpeed,
  }) {
    if (carSpeed.abs() < 15.0) return false;
    return getActiveSignal(
          signalTimer,
          isHorizontalRoad: isHorizontalRoad,
        ) ==
        LightColor.red;
  }

  /// Helper to determine if a traffic light facing [facingAngle] points toward the player
  static bool isPointingAtPlayer({
    required double lightX,
    required double lightY,
    required double facingAngle,
    required double playerX,
    required double playerY,
    double? playerAngle,
  }) {
    final double dx = playerX - lightX;
    final double dy = playerY - lightY;
    final double dist = sqrt(dx * dx + dy * dy);
    if (dist < 0.001) return false;

    final double dirX = dx / dist;
    final double dirY = dy / dist;
    final double faceX = cos(facingAngle);
    final double faceY = sin(facingAngle);

    if ((dirX * faceX + dirY * faceY) < 0.707) return false;

    if (playerAngle != null) {
      final double lookX = cos(playerAngle);
      final double lookY = sin(playerAngle);
      if ((lookX * faceX + lookY * faceY) > -0.707) return false;
    }

    return true;
  }

  /// Draws a 2.5D projected traffic light pole and glowing lamps (only when facing player)
  static void drawTrafficLightPole(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    required LightColor activeColor,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 155.0 * scale;
    final double poleWidth = max(2.0, 5.5 * scale);
    final double boxWidth = max(6.0, 22.0 * scale);
    final double boxHeight = max(14.0, 54.0 * scale);
    final double topY = baseY - poleHeight;

    // Base shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: boxWidth * 1.4,
        height: max(2.0, 6.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Vertical pole
    canvas.drawRect(
      Rect.fromLTWH(
        x - poleWidth / 2,
        topY + boxHeight * 0.5,
        poleWidth,
        poleHeight - boxHeight * 0.5,
      ),
      Paint()..color = const Color(0xFF424242),
    );

    // Signal housing box
    final boxRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, topY + boxHeight * 0.5),
        width: boxWidth,
        height: boxHeight,
      ),
      Radius.circular(max(2.0, 4.0 * scale)),
    );
    canvas.drawRRect(boxRect, Paint()..color = const Color(0xFF1E1E1E));

    // Only draw the yellow visor border and lamps when facing the player
    if (isFacingPlayer) {
      if (scale > 0.15) {
        canvas.drawRRect(
          boxRect,
          Paint()
            ..color = const Color(0xFFFFB300)
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.0, 1.8 * scale),
        );
      }

      // Signal lenses (Red, Yellow, Green)
      final double lensRadius = max(1.5, 5.8 * scale);
      final double spacing = boxHeight * 0.28;
      final double centerY = topY + boxHeight * 0.5;

      _drawSignalLamp(
        canvas,
        Offset(x, centerY - spacing),
        lensRadius,
        isOn: activeColor == LightColor.red,
        onColor: const Color(0xFFFF1744),
        offColor: const Color(0xFF4A1219),
      );
      _drawSignalLamp(
        canvas,
        Offset(x, centerY),
        lensRadius,
        isOn: activeColor == LightColor.yellow,
        onColor: const Color(0xFFFFEA00),
        offColor: const Color(0xFF4D4610),
      );
      _drawSignalLamp(
        canvas,
        Offset(x, centerY + spacing),
        lensRadius,
        isOn: activeColor == LightColor.green,
        onColor: const Color(0xFF00E676),
        offColor: const Color(0xFF0E4728),
      );
    } else {
      // Back/side of the traffic light housing (metallic mounting plate)
      final backPlateRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, topY + boxHeight * 0.5),
          width: boxWidth * 0.7,
          height: boxHeight * 0.85,
        ),
        Radius.circular(max(1.0, 2.5 * scale)),
      );
      canvas.drawRRect(backPlateRect, Paint()..color = const Color(0xFF2E2E2E));
    }
  }

  static void _drawSignalLamp(
    Canvas canvas,
    Offset center,
    double radius, {
    required bool isOn,
    required Color onColor,
    required Color offColor,
  }) {
    if (isOn) {
      canvas.drawCircle(
        center,
        radius * 1.7,
        Paint()..color = onColor.withValues(alpha: 0.35),
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = isOn ? onColor : offColor,
    );
  }
}
