import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/driving_game.dart';
import 'traffic_light.dart';

enum VehicleBodyType { sedan, jeepney }

enum VehicleViewAngle { rear, front, side }

class NpcVehicle {
  double worldX;
  double worldY;
  double angle; // Radians: 0 = East, pi/2 = South, pi = West, -pi/2 = North
  double speed;
  final int colorIndex;
  final VehicleBodyType bodyType;
  double turnCooldown = 0.0;
  bool hasTurnedInIntersection = false;
  double npcWaitTimer = 0.0;
  double deadlockBypassTimer = 0.0;

  NpcVehicle({
    required this.worldX,
    required this.worldY,
    required this.angle,
    required this.speed,
    required this.colorIndex,
    this.bodyType = VehicleBodyType.sedan,
  });
}

class NpcTrafficManager {
  final List<NpcVehicle> vehicles = [];
  final List<Map<String, double>> _borderEntrances = [];
  final Random _rand = Random();
  final Map<String, ui.Image> _vehicleSprites = {};

  static const List<Color> _carColors = [
    Color(0xFFD32F2F), // Red Sedan
    Color(0xFF1976D2), // Blue Hatchback
    Color(0xFFFBC02D), // Yellow Taxi / Jeepney
    Color(0xFF388E3C), // Green SUV
    Color(0xFF7B1FA2), // Purple Sedan
    Color(0xFFF57C00), // Orange Van
    Color(0xFFECEFF1), // White Sedan
  ];

  /// Pre-bakes front, rear, and side sprites for all vehicle colors & types
  Future<void> bakeVehicleSprites() async {
    _vehicleSprites.clear();
    for (int c = 0; c < _carColors.length; c++) {
      for (final type in VehicleBodyType.values) {
        for (final view in VehicleViewAngle.values) {
          final String key = [c, type.index, view.index].join('-');
          _vehicleSprites[key] = await _renderSpriteToImage(
            baseColor: _carColors[c],
            type: type,
            view: view,
          );
        }
      }
    }
  }

  Future<ui.Image> _renderSpriteToImage({
    required Color baseColor,
    required VehicleBodyType type,
    required VehicleViewAngle view,
  }) async {
    final bool isSide = view == VehicleViewAngle.side;
    final bool isJeepney = type == VehicleBodyType.jeepney;

    final int imgW = isSide ? (isJeepney ? 170 : 140) : (isJeepney ? 104 : 96);
    final int imgH = isJeepney ? 92 : 76;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final double w = imgW.toDouble();
    final double h = imgH.toDouble();

    final Color darkShade = Color.lerp(baseColor, Colors.black, 0.28)!;
    final Color lightHighlight = Color.lerp(baseColor, Colors.white, 0.25)!;
    final Paint bodyPaint = Paint()..color = baseColor;
    final Paint shadePaint = Paint()..color = darkShade;
    final Paint highlightPaint = Paint()..color = lightHighlight;
    final Paint glassPaint = Paint()..color = const Color(0xFF263238);
    final Paint glassReflect = Paint()
      ..color = Colors.white.withValues(alpha: 0.22);
    final Paint tirePaint = Paint()..color = const Color(0xFF151515);
    final Paint rimPaint = Paint()..color = const Color(0xFFB0BEC5);
    final Paint bumperPaint = Paint()..color = const Color(0xFF37474F);

    if (isSide) {
      final double wheelR = isJeepney ? 12.0 : 11.0;
      final double chassisBottom = h - wheelR * 0.85;
      final double chassisTop = isJeepney ? h * 0.44 : h * 0.48;
      final double roofTop = isJeepney ? h * 0.14 : h * 0.20;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(6, chassisTop, w - 6, chassisBottom),
          const Radius.circular(8),
        ),
        bodyPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(10, chassisTop + 3, w - 20, 4),
        highlightPaint,
      );

      final double cabinLeft = isJeepney ? 26.0 : w * 0.22;
      final double cabinRight = isJeepney ? w - 10.0 : w * 0.80;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(cabinLeft, roofTop, cabinRight, chassisTop + 4),
          const Radius.circular(7),
        ),
        bodyPaint,
      );

      if (isJeepney) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              cabinLeft + 4,
              roofTop + 5,
              cabinLeft + 24,
              chassisTop,
            ),
            const Radius.circular(3),
          ),
          glassPaint,
        );
        for (double wx = cabinLeft + 32; wx < cabinRight - 18; wx += 22) {
          canvas.drawRect(
            Rect.fromLTWH(wx, roofTop + 6, 16, chassisTop - roofTop - 7),
            glassPaint,
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(14, chassisTop + 10, w - 28, 5),
          Paint()..color = const Color(0xFFD32F2F),
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              cabinLeft + 5,
              roofTop + 5,
              cabinRight - 5,
              chassisTop,
            ),
            const Radius.circular(4),
          ),
          glassPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            (cabinLeft + cabinRight) * 0.5 - 2,
            roofTop + 4,
            4,
            chassisTop - roofTop - 4,
          ),
          bodyPaint,
        );
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(3, chassisBottom - 9, 10, 8),
          const Radius.circular(3),
        ),
        bumperPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 13, chassisBottom - 9, 10, 8),
          const Radius.circular(3),
        ),
        bumperPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(5, chassisTop + 5, 5, 7),
        Paint()..color = const Color(0xFFFFF59D),
      );
      canvas.drawRect(
        Rect.fromLTWH(w - 10, chassisTop + 5, 5, 7),
        Paint()..color = const Color(0xFFE53935),
      );

      final double frontWheelX = w * 0.23;
      final double rearWheelX = w * 0.77;
      for (final wx in [frontWheelX, rearWheelX]) {
        canvas.drawCircle(Offset(wx, chassisBottom), wheelR, tirePaint);
        canvas.drawCircle(Offset(wx, chassisBottom), wheelR * 0.52, rimPaint);
      }
    } else {
      final bool isFront = view == VehicleViewAngle.front;
      final double tireW = 14.0;
      final double tireH = 12.0;
      final double bodyBottom = h - 7.0;
      final double bodyTop = isJeepney ? h * 0.40 : h * 0.46;
      final double roofTop = isJeepney ? h * 0.12 : h * 0.18;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(10, bodyBottom - tireH + 4, tireW, tireH),
          const Radius.circular(3),
        ),
        tirePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 10 - tireW, bodyBottom - tireH + 4, tireW, tireH),
          const Radius.circular(3),
        ),
        tirePaint,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, bodyTop - 2, 9, 7),
          const Radius.circular(2),
        ),
        shadePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 13, bodyTop - 2, 9, 7),
          const Radius.circular(2),
        ),
        shadePaint,
      );

      final double roofInset = isJeepney ? 15.0 : 18.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(roofInset, roofTop, w - roofInset, bodyTop + 6),
          const Radius.circular(8),
        ),
        bodyPaint,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            roofInset + 5,
            roofTop + 5,
            w - roofInset - 5,
            bodyTop + 1,
          ),
          const Radius.circular(5),
        ),
        glassPaint,
      );
      canvas.drawLine(
        Offset(roofInset + 10, roofTop + 8),
        Offset(roofInset + 20, bodyTop - 2),
        glassReflect..strokeWidth = 3,
      );

      if (isJeepney) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * 0.5, roofTop + 3),
            width: 34,
            height: 6,
          ),
          Paint()..color = const Color(0xFFFFEB3B),
        );
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(9, bodyTop, w - 9, bodyBottom),
          const Radius.circular(7),
        ),
        bodyPaint,
      );
      canvas.drawRect(
        Rect.fromLTRB(14, bodyTop + 2, w - 14, bodyTop + 5),
        highlightPaint,
      );

      if (isFront) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w * 0.5, bodyTop + (bodyBottom - bodyTop) * 0.52),
              width: w * 0.34,
              height: 10,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF212121),
        );
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * 0.5, bodyTop + (bodyBottom - bodyTop) * 0.55),
            width: 20,
            height: 8,
          ),
          Paint()..color = Colors.white,
        );
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(8, bodyBottom - 7, w - 8, bodyBottom),
          const Radius.circular(3),
        ),
        bumperPaint,
      );

      final Paint lampPaint = Paint()
        ..color = isFront ? const Color(0xFFFFF9C4) : const Color(0xFFD50000);
      final double lampY = bodyTop + (bodyBottom - bodyTop) * 0.36;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(13, lampY, 14, 7),
          const Radius.circular(2),
        ),
        lampPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 27, lampY, 14, 7),
          const Radius.circular(2),
        ),
        lampPaint,
      );
    }

    final picture = recorder.endRecording();
    return picture.toImage(imgW, imgH);
  }

  bool _isDrivableRoad(TileType t) {
    return t == TileType.asphalt ||
        t == TileType.centerLineH ||
        t == TileType.centerLineV ||
        t == TileType.laneLineH ||
        t == TileType.laneLineV ||
        t == TileType.intersection ||
        t == TileType.crosswalkH ||
        t == TileType.crosswalkV;
  }

  /// Finds the RoadMarkingZone containing (wx, wy).
  /// When [strictOrientationHeading] is provided, ONLY returns a zone whose orientation matches that heading!
  RoadMarkingZone? _getRoadZoneAt(
    double wx,
    double wy,
    List roadZones, {
    double? strictOrientationHeading,
  }) {
    final Offset pt = Offset(wx, wy);
    for (final z in roadZones) {
      if (z.bounds.contains(pt)) {
        if (strictOrientationHeading != null) {
          final bool headingHoriz =
              cos(strictOrientationHeading).abs() >
              sin(strictOrientationHeading).abs();
          if (z.isHorizontal != headingHoriz) continue;
        }
        return z;
      }
    }
    return null;
  }

  /// True only when (wx, wy) is actually inside the circular rotunda ring
  bool _isInsideRotundaRing(double wx, double wy, Rect? rotundaRect) {
    if (rotundaRect == null || !rotundaRect.contains(Offset(wx, wy))) {
      return false;
    }
    final double circleRadius =
        min(rotundaRect.width, rotundaRect.height) * 0.46;
    final Offset circleCenter = Offset(
      rotundaRect.left + circleRadius,
      rotundaRect.top + circleRadius,
    );
    final double dist = hypot(wx - circleCenter.dx, wy - circleCenter.dy);
    return dist <= circleRadius;
  }

  /// Checks if (wx, wy) is on the valid side/direction of its RoadMarkingZone (or 6-lane tile fallback)
  bool _isValidLaneForHeading(
    double wx,
    double wy,
    double heading, {
    required List roadZones,
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    final RoadMarkingZone? zone = _getRoadZoneAt(
      wx,
      wy,
      roadZones,
      strictOrientationHeading: heading,
    );
    if (zone != null) {
      if (!zone.isTwoWay && zone.oneWayAngle != null) {
        final double dot =
            cos(heading) * cos(zone.oneWayAngle!) +
            sin(heading) * sin(zone.oneWayAngle!);
        return dot > 0.7;
      }
      if (zone.isHorizontal) {
        return cos(heading) > 0
            ? wy >= zone.bounds.center.dy
            : wy <= zone.bounds.center.dy;
      } else {
        return sin(heading) > 0
            ? wx <= zone.bounds.center.dx
            : wx >= zone.bounds.center.dx;
      }
    }
    final int col = (wx / tileSize).floor().clamp(1, mapCols - 2);
    final int row = (wy / tileSize).floor().clamp(1, mapRows - 2);
    return _isRightHandLaneTile(
      col,
      row,
      heading,
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
    );
  }

  /// Computes the target lane center coordinate inside a RoadMarkingZone (or tile fallback)
  Offset _alignToRoadZone(
    double wx,
    double wy,
    double heading, {
    required List roadZones,
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    final RoadMarkingZone? zone = _getRoadZoneAt(
      wx,
      wy,
      roadZones,
      strictOrientationHeading: heading,
    );
    if (zone != null) {
      if (zone.isTwoWay) {
        if (zone.isHorizontal) {
          final double halfH = zone.bounds.height * 0.25;
          final double targetY = cos(heading) > 0
              ? zone.bounds.center.dy + halfH
              : zone.bounds.center.dy - halfH;
          return Offset(wx, targetY);
        } else {
          final double halfW = zone.bounds.width * 0.25;
          final double targetX = sin(heading) > 0
              ? zone.bounds.center.dx - halfW
              : zone.bounds.center.dx + halfW;
          return Offset(targetX, wy);
        }
      } else {
        if (zone.isHorizontal) {
          final double clampedY = wy.clamp(
            zone.bounds.top + tileSize * 0.5,
            zone.bounds.bottom - tileSize * 0.5,
          );
          return Offset(wx, clampedY);
        } else {
          final double clampedX = wx.clamp(
            zone.bounds.left + tileSize * 0.5,
            zone.bounds.right - tileSize * 0.5,
          );
          return Offset(clampedX, wy);
        }
      }
    }
    return _snapToRightHandLane(
      wx,
      wy,
      heading,
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
    );
  }

  /// Strict Philippine Right-Hand Traffic fallback check (supports up to 6-lane wide avenues!)
  bool _isRightHandLaneTile(
    int col,
    int row,
    double heading, {
    required List worldGrid,
    required int mapRows,
    required int mapCols,
  }) {
    if (row < 1 || row >= mapRows - 1 || col < 1 || col >= mapCols - 1) {
      return false;
    }
    final TileType here = worldGrid[row][col];
    if (!_isDrivableRoad(here)) return false;
    final bool movingHorizontally = cos(heading).abs() > sin(heading).abs();
    final TileType expectedCenterLine = movingHorizontally
        ? TileType.centerLineH
        : TileType.centerLineV;
    if (here == expectedCenterLine) return false;
    final int rightDc = (-sin(heading)).round();
    final int rightDr = (cos(heading)).round();
    final int leftDc = -rightDc;
    final int leftDr = -rightDr;
    for (int step = 1; step <= 4; step++) {
      final int rc = col + rightDc * step;
      final int rr = row + rightDr * step;
      if (rr >= 0 && rr < mapRows && rc >= 0 && rc < mapCols) {
        if (worldGrid[rr][rc] == expectedCenterLine) return false;
      }
    }
    for (int step = 1; step <= 4; step++) {
      final int lc = col + leftDc * step;
      final int lr = row + leftDr * step;
      if (lr >= 0 && lr < mapRows && lc >= 0 && lc < mapCols) {
        if (worldGrid[lr][lc] == expectedCenterLine) return true;
      }
    }
    return false;
  }

  /// Gently aligns the vehicle to its right-hand lane ONLY when a yellow centerLine is nearby
  Offset _snapToRightHandLane(
    double wx,
    double wy,
    double heading, {
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    final int col = (wx / tileSize).floor().clamp(1, mapCols - 2);
    final int row = (wy / tileSize).floor().clamp(1, mapRows - 2);
    final int rightDc = (-sin(heading)).round();
    final int rightDr = (cos(heading)).round();
    for (final step in [0, 1, -1, 2, -2, 3, -3]) {
      final int tc = col + rightDc * step;
      final int tr = row + rightDr * step;
      if (_isRightHandLaneTile(
        tc,
        tr,
        heading,
        worldGrid: worldGrid,
        mapRows: mapRows,
        mapCols: mapCols,
      )) {
        final double tileCenterX = tc * tileSize + tileSize * 0.5;
        final double tileCenterY = tr * tileSize + tileSize * 0.5;
        final bool movingHorizontally = cos(heading).abs() > sin(heading).abs();
        return movingHorizontally
            ? Offset(wx, tileCenterY)
            : Offset(tileCenterX, wy);
      }
    }
    return Offset(wx, wy);
  }

  /// Smooth circular Counter-Clockwise steering centered in the middle of the rotunda road
  double _getRotundaSmoothCcwAngle(double wx, double wy, Rect rotunda) {
    final double circleRadius = min(rotunda.width, rotunda.height) * 0.46;
    final double cx = rotunda.left + circleRadius;
    final double cy = rotunda.top + circleRadius;
    final double dx = wx - cx;
    final double dy = wy - cy;
    final double r = max(1.0, sqrt(dx * dx + dy * dy));
    final double idealRadius = circleRadius * 0.68;
    final double radialError = r - idealRadius;
    final double tx = dy / r;
    final double ty = -dx / r;
    final double inwardPull = (radialError / max(40.0, idealRadius)).clamp(
      -0.75,
      0.75,
    );
    final double vx = tx - (dx / r) * inwardPull;
    final double vy = ty - (dy / r) * inwardPull;
    return atan2(vy, vx);
  }

  /// True when the vehicle is in an open intersection
  bool _isAtIntersection(
    int col,
    int row,
    double heading, {
    required List worldGrid,
    required int mapRows,
    required int mapCols,
  }) {
    if (row < 3 || row >= mapRows - 3 || col < 3 || col >= mapCols - 3) {
      return false;
    }
    final int rightDc = (-sin(heading)).round();
    final int rightDr = (cos(heading)).round();
    final bool roadOnRight = _isDrivableRoad(
      worldGrid[row + rightDr * 2][col + rightDc * 2],
    );
    final bool roadOnLeft = _isDrivableRoad(
      worldGrid[row - rightDr * 2][col - rightDc * 2],
    );
    return roadOnRight && roadOnLeft;
  }

  /// Finds the nearest drivable road tile center when a vehicle ends up on a curb/grass edge
  Offset? _findNearestDrivableTileCenter(
    double wx,
    double wy, {
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    final int baseCol = (wx / tileSize).floor().clamp(1, mapCols - 2);
    final int baseRow = (wy / tileSize).floor().clamp(1, mapRows - 2);
    Offset? best;
    double bestDist = double.infinity;
    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final int r = baseRow + dr;
        final int c = baseCol + dc;
        if (r < 1 || r >= mapRows - 1 || c < 1 || c >= mapCols - 1) continue;
        if (_isDrivableRoad(worldGrid[r][c])) {
          final double cx = c * tileSize + tileSize * 0.5;
          final double cy = r * tileSize + tileSize * 0.5;
          final double d = hypot(cx - wx, cy - wy);
          if (d < bestDist) {
            bestDist = d;
            best = Offset(cx, cy);
          }
        }
      }
    }
    return best;
  }

  /// Scans all roads directly connected to the 4 outer borders of the map for valid inward entry points
  void _buildBorderEntrances({
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required List roadZones,
  }) {
    _borderEntrances.clear();
    void tryAddBorderTile(int r, int c, double inwardHeading) {
      if (r < 0 || r >= mapRows || c < 0 || c >= mapCols) return;
      if (!_isDrivableRoad(worldGrid[r][c])) return;
      final double wx = c * tileSize + tileSize * 0.5;
      final double wy = r * tileSize + tileSize * 0.5;
      final double testX = wx + cos(inwardHeading) * (tileSize * 2.0);
      final double testY = wy + sin(inwardHeading) * (tileSize * 2.0);
      final int tc = (testX / tileSize).floor().clamp(1, mapCols - 2);
      final int tr = (testY / tileSize).floor().clamp(1, mapRows - 2);
      if (_isDrivableRoad(worldGrid[tr][tc]) &&
          _isValidLaneForHeading(
            testX,
            testY,
            inwardHeading,
            roadZones: roadZones,
            worldGrid: worldGrid,
            mapRows: mapRows,
            mapCols: mapCols,
            tileSize: tileSize,
          )) {
        final Offset aligned = _alignToRoadZone(
          testX,
          testY,
          inwardHeading,
          roadZones: roadZones,
          worldGrid: worldGrid,
          mapRows: mapRows,
          mapCols: mapCols,
          tileSize: tileSize,
        );
        final double spawnX = (inwardHeading == 0.0 || inwardHeading == pi)
            ? wx
            : aligned.dx;
        final double spawnY =
            (inwardHeading == pi / 2 || inwardHeading == -pi / 2)
            ? wy
            : aligned.dy;
        _borderEntrances.add({
          'x': spawnX,
          'y': spawnY,
          'angle': inwardHeading,
        });
      }
    }

    for (int c = 2; c < mapCols - 2; c++) {
      tryAddBorderTile(1, c, pi / 2);
    }
    for (int c = 2; c < mapCols - 2; c++) {
      tryAddBorderTile(mapRows - 2, c, -pi / 2);
    }
    for (int r = 2; r < mapRows - 2; r++) {
      tryAddBorderTile(r, 1, 0.0);
    }
    for (int r = 2; r < mapRows - 2; r++) {
      tryAddBorderTile(r, mapCols - 2, pi);
    }
  }

  /// Teleports a vehicle that reached the map boundary to a random border road entrance
  bool _teleportToBorderEntrance(
    NpcVehicle v, {
    required double playerX,
    required double playerY,
  }) {
    if (_borderEntrances.isEmpty) return false;
    final candidates = List<Map<String, double>>.from(_borderEntrances)
      ..shuffle(_rand);
    for (final entry in candidates) {
      final double sx = entry['x']!;
      final double sy = entry['y']!;
      if (hypot(sx - playerX, sy - playerY) < 420) continue;
      if (vehicles.any(
        (other) =>
            !identical(other, v) &&
            hypot(other.worldX - sx, other.worldY - sy) < 220,
      )) {
        continue;
      }
      v.worldX = sx;
      v.worldY = sy;
      v.angle = entry['angle']!;
      v.speed = 130.0;
      v.turnCooldown = 1.5;
      v.hasTurnedInIntersection = false;
      v.npcWaitTimer = 0.0;
      v.deadlockBypassTimer = 0.0;
      return true;
    }
    return false;
  }

  /// Spawns AI vehicles strictly inside valid right-hand or one-way lanes
  void spawnTraffic({
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required double playerX,
    required double playerY,
    required List<WorldProp> worldProps,
    List roadZones = const [],
    int count = 35,
  }) {
    vehicles.clear();
    _buildBorderEntrances(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      roadZones: roadZones,
    );
    const List dirs = [0.0, pi / 2, pi, -pi / 2];
    final List<Map<String, dynamic>> validSpawns = [];
    for (int r = 3; r < mapRows - 3; r++) {
      for (int c = 3; c < mapCols - 3; c++) {
        if (!_isDrivableRoad(worldGrid[r][c])) continue;
        final double wx = c * tileSize + tileSize * 0.5;
        final double wy = r * tileSize + tileSize * 0.5;
        if (hypot(wx - playerX, wy - playerY) < 450) continue;
        for (final d in dirs) {
          if (_isValidLaneForHeading(
            wx,
            wy,
            d,
            roadZones: roadZones,
            worldGrid: worldGrid,
            mapRows: mapRows,
            mapCols: mapCols,
            tileSize: tileSize,
          )) {
            final int aheadC = c + cos(d).round() * 2;
            final int aheadR = r + sin(d).round() * 2;
            if (aheadR >= 2 &&
                aheadR < mapRows - 2 &&
                aheadC >= 2 &&
                aheadC < mapCols - 2 &&
                _isDrivableRoad(worldGrid[aheadR][aheadC])) {
              validSpawns.add({'x': wx, 'y': wy, 'angle': d});
            }
          }
        }
      }
    }
    if (validSpawns.isEmpty) return;
    validSpawns.shuffle(_rand);
    for (final s in validSpawns) {
      if (vehicles.length >= count) break;
      final double sx = s['x'];
      final double sy = s['y'];
      if (_collidesWithWorldProp(sx, sy, worldProps)) continue;
      if (vehicles.any((v) => hypot(v.worldX - sx, v.worldY - sy) < 260)) {
        continue;
      }
      vehicles.add(
        NpcVehicle(
          worldX: sx,
          worldY: sy,
          angle: s['angle'],
          speed: 140.0,
          colorIndex: _rand.nextInt(_carColors.length),
          bodyType: _rand.nextInt(4) == 0
              ? VehicleBodyType.jeepney
              : VehicleBodyType.sedan,
        ),
      );
    }
  }

  void update(
    double dt, {
    required List worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required TileType Function(double wx, double wy) getTileAtWorld,
    required List<WorldProp> worldProps,
    required Map<String, Rect> scenarioZones,
    required double signalTimer,
    required double playerX,
    required double playerY,
    List pedestrians = const [],
    List roadZones = const [],
  }) {
    if (_borderEntrances.isEmpty) {
      _buildBorderEntrances(
        worldGrid: worldGrid,
        mapRows: mapRows,
        mapCols: mapCols,
        tileSize: tileSize,
        roadZones: roadZones,
      );
    }
    final Rect? rotundaZone = scenarioZones['zone_rotunda'];
    for (final v in vehicles) {
      if (v.turnCooldown > 0) v.turnCooldown -= dt;
      if (v.deadlockBypassTimer > 0) v.deadlockBypassTimer -= dt;
      // Check if the vehicle has reached the outer map boundary -> teleport to another border road entrance!
      final int curCol = (v.worldX / tileSize).floor();
      final int curRow = (v.worldY / tileSize).floor();
      final bool atMapEdge =
          (curCol <= 1 && cos(v.angle) < -0.5) ||
          (curCol >= mapCols - 2 && cos(v.angle) > 0.5) ||
          (curRow <= 1 && sin(v.angle) < -0.5) ||
          (curRow >= mapRows - 2 && sin(v.angle) > 0.5);
      if (atMapEdge) {
        if (_teleportToBorderEntrance(v, playerX: playerX, playerY: playerY)) {
          continue;
        }
      }
      double targetMaxSpeed = 165.0;
      final Offset pos = Offset(v.worldX, v.worldY);
      final bool inRotunda = _isInsideRotundaRing(
        v.worldX,
        v.worldY,
        rotundaZone,
      );
      for (final entry in scenarioZones.entries) {
        if (entry.value.contains(pos)) {
          if (entry.key == 'zone_expressway') targetMaxSpeed = 300.0;
          if (entry.key == 'zone_multilane') targetMaxSpeed = 240.0;
          if (entry.key == 'zone_rotunda' && inRotunda) targetMaxSpeed = 115.0;
          if (entry.key == 'zone_school_pedestrian') targetMaxSpeed = 75.0;
          break;
        }
      }
      bool mustStop = false;
      bool blockedByNpc = false;
      // 1. Stop for Red/Yellow Traffic Lights directly facing this vehicle
      for (final prop in worldProps) {
        if (prop.kind != PropKind.trafficLight) continue;
        final double dx = prop.worldX - v.worldX;
        final double dy = prop.worldY - v.worldY;
        final double dist = sqrt(dx * dx + dy * dy);
        if (dist > 165) continue;
        final double forwardDot =
            (dx * cos(v.angle) + dy * sin(v.angle)) / max(1.0, dist);
        final bool lightFacingCar = TrafficLightSystem.isPointingAtPlayer(
          lightX: prop.worldX,
          lightY: prop.worldY,
          facingAngle: prop.facingAngle,
          playerX: v.worldX,
          playerY: v.worldY,
          playerAngle: v.angle,
        );
        if (forwardDot > 0.75 && lightFacingCar && dist > 45 && dist < 140) {
          final LightColor signal = TrafficLightSystem.getActiveSignal(
            signalTimer,
            isHorizontalRoad: prop.isHorizontalRoad,
          );
          if (signal == LightColor.red || signal == LightColor.yellow) {
            mustStop = true;
            break;
          }
        }
      }
      // 2. Yield to pedestrians ahead
      if (!mustStop) {
        for (final ped in pedestrians) {
          final double dx = ped.worldX - v.worldX;
          final double dy = ped.worldY - v.worldY;
          final double d = sqrt(dx * dx + dy * dy);
          if (d < 120) {
            final double forwardDot =
                (dx * cos(v.angle) + dy * sin(v.angle)) / max(1.0, d);
            if (forwardDot > 0.85) {
              mustStop = true;
              break;
            }
          }
        }
      }
      // 3. Brake for PlayerCar ahead in the same lane
      if (!mustStop) {
        final double toPlayerX = playerX - v.worldX;
        final double toPlayerY = playerY - v.worldY;
        final double playerDist = sqrt(
          toPlayerX * toPlayerX + toPlayerY * toPlayerY,
        );
        if (playerDist < 130) {
          final double dot =
              (toPlayerX * cos(v.angle) + toPlayerY * sin(v.angle)) /
              max(1.0, playerDist);
          if (dot > 0.92) mustStop = true;
        }
      }
      // 4. Brake ONLY for another NpcVehicle directly ahead in the SAME lane (unless breaking deadlock)
      if (!mustStop && v.deadlockBypassTimer <= 0) {
        for (final other in vehicles) {
          if (identical(other, v)) continue;
          final double dx = other.worldX - v.worldX;
          final double dy = other.worldY - v.worldY;
          final double d = sqrt(dx * dx + dy * dy);
          if (d < 125) {
            final double forwardDot =
                (dx * cos(v.angle) + dy * sin(v.angle)) / max(1.0, d);
            final double sameDirDot =
                cos(v.angle) * cos(other.angle) +
                sin(v.angle) * sin(other.angle);
            if (forwardDot > 0.93 && sameDirDot > 0.80) {
              mustStop = true;
              blockedByNpc = true;
              break;
            }
          }
        }
      }
      // Break corner mutual-yield deadlocks if waiting on another NPC for > 1.8s
      if (blockedByNpc && v.speed < 8.0) {
        v.npcWaitTimer += dt;
        if (v.npcWaitTimer >= 1.8) {
          v.deadlockBypassTimer = 1.4;
          v.npcWaitTimer = 0.0;
          mustStop = false;
        }
      } else {
        v.npcWaitTimer = 0.0;
      }
      // 5. Smooth acceleration or braking
      if (mustStop) {
        v.speed = max(0.0, v.speed - 360.0 * dt);
      } else if (v.speed < targetMaxSpeed) {
        v.speed = min(targetMaxSpeed, v.speed + 180.0 * dt);
      } else {
        v.speed = max(targetMaxSpeed, v.speed - 200.0 * dt);
      }
      // 6. Structured Navigation (Smooth Circular CCW Rotunda OR RoadMarkingZone / Grid)
      final int col = (v.worldX / tileSize).floor().clamp(1, mapCols - 2);
      final int row = (v.worldY / tileSize).floor().clamp(1, mapRows - 2);
      final double lookAheadX = v.worldX + cos(v.angle) * (tileSize * 0.85);
      final double lookAheadY = v.worldY + sin(v.angle) * (tileSize * 0.85);
      final TileType aheadTile = getTileAtWorld(lookAheadX, lookAheadY);
      final bool atIntersection = _isAtIntersection(
        col,
        row,
        v.angle,
        worldGrid: worldGrid,
        mapRows: mapRows,
        mapCols: mapCols,
      );
      if (!atIntersection && !inRotunda) {
        v.hasTurnedInIntersection = false;
      }
      final RoadMarkingZone? currentZone = _getRoadZoneAt(
        v.worldX,
        v.worldY,
        roadZones,
        strictOrientationHeading: v.angle,
      );
      if (currentZone != null &&
          !currentZone.isTwoWay &&
          currentZone.oneWayAngle != null &&
          !inRotunda) {
        v.angle = currentZone.oneWayAngle!;
      }
      if (inRotunda && rotundaZone != null) {
        final double smoothCcw = _getRotundaSmoothCcwAngle(
          v.worldX,
          v.worldY,
          rotundaZone,
        );
        final double cardinalTangential = _snapToCardinal(smoothCcw);
        final double rightExitAngle = cardinalTangential + pi / 2;
        bool exitedRotunda = false;
        if (!v.hasTurnedInIntersection &&
            v.turnCooldown <= 0 &&
            _rand.nextDouble() < 0.14) {
          for (final mult in [3.5, 5.0, 6.5, 8.0]) {
            final double exitCheckX =
                v.worldX + cos(rightExitAngle) * (tileSize * mult);
            final double exitCheckY =
                v.worldY + sin(rightExitAngle) * (tileSize * mult);
            final int ec = (exitCheckX / tileSize).floor().clamp(
              1,
              mapCols - 2,
            );
            final int er = (exitCheckY / tileSize).floor().clamp(
              1,
              mapRows - 2,
            );
            if (_isDrivableRoad(worldGrid[er][ec]) &&
                _isValidLaneForHeading(
                  exitCheckX,
                  exitCheckY,
                  rightExitAngle,
                  roadZones: roadZones,
                  worldGrid: worldGrid,
                  mapRows: mapRows,
                  mapCols: mapCols,
                  tileSize: tileSize,
                )) {
              final Offset exitLanePos = _alignToRoadZone(
                exitCheckX,
                exitCheckY,
                rightExitAngle,
                roadZones: roadZones,
                worldGrid: worldGrid,
                mapRows: mapRows,
                mapCols: mapCols,
                tileSize: tileSize,
              );
              v.worldX = exitLanePos.dx;
              v.worldY = exitLanePos.dy;
              v.angle = rightExitAngle;
              v.hasTurnedInIntersection = true;
              v.turnCooldown = 3.0;
              exitedRotunda = true;
              break;
            }
          }
        }
        if (!exitedRotunda) {
          v.angle = smoothCcw;
        }
      } else {
        v.angle = _snapToCardinal(v.angle);
        if (!_isDrivableRoad(aheadTile)) {
          final List turnChoices = [v.angle + pi / 2, v.angle - pi / 2]
            ..shuffle(_rand);
          bool foundTurn = false;
          for (final cand in turnChoices) {
            // Scan up to 7 tiles along cand so we always reach past wide corner junctions into the next zone!
            for (final mult in [2.0, 3.5, 5.0, 6.5]) {
              final double tx = v.worldX + cos(cand) * (tileSize * mult);
              final double ty = v.worldY + sin(cand) * (tileSize * mult);
              final int tc = (tx / tileSize).floor().clamp(1, mapCols - 2);
              final int tr = (ty / tileSize).floor().clamp(1, mapRows - 2);
              if (!_isDrivableRoad(worldGrid[tr][tc])) continue;
              final RoadMarkingZone? targetZone = _getRoadZoneAt(
                tx,
                ty,
                roadZones,
                strictOrientationHeading: cand,
              );
              final bool zoneAllows =
                  targetZone == null ||
                  targetZone.isTwoWay ||
                  (targetZone.oneWayAngle != null &&
                      (cos(cand) * cos(targetZone.oneWayAngle!) +
                              sin(cand) * sin(targetZone.oneWayAngle!)) >
                          0.7);
              if (!zoneAllows) continue;
              final Offset alignedTurn = _alignToRoadZone(
                tx,
                ty,
                cand,
                roadZones: roadZones,
                worldGrid: worldGrid,
                mapRows: mapRows,
                mapCols: mapCols,
                tileSize: tileSize,
              );
              final bool newHoriz = cos(cand).abs() > sin(cand).abs();
              final double turnX = newHoriz
                  ? v.worldX + cos(cand) * (tileSize * 1.0)
                  : alignedTurn.dx;
              final double turnY = newHoriz
                  ? alignedTurn.dy
                  : v.worldY + sin(cand) * (tileSize * 1.0);
              if (_isDrivableRoad(getTileAtWorld(turnX, turnY))) {
                v.worldX = turnX;
                v.worldY = turnY;
                v.angle = cand;
                v.hasTurnedInIntersection = true;
                v.turnCooldown = 1.5;
                foundTurn = true;
                break;
              }
            }
            if (foundTurn) break;
          }
          if (!foundTurn) {
            final double uTurnAngle = v.angle + pi;
            final Offset oppositeLane = _alignToRoadZone(
              v.worldX,
              v.worldY,
              uTurnAngle,
              roadZones: roadZones,
              worldGrid: worldGrid,
              mapRows: mapRows,
              mapCols: mapCols,
              tileSize: tileSize,
            );
            if (_isDrivableRoad(
              getTileAtWorld(oppositeLane.dx, oppositeLane.dy),
            )) {
              v.worldX = oppositeLane.dx;
              v.worldY = oppositeLane.dy;
            }
            v.angle = uTurnAngle;
            v.hasTurnedInIntersection = true;
            v.turnCooldown = 1.5;
          }
        } else if (atIntersection &&
            !v.hasTurnedInIntersection &&
            v.turnCooldown <= 0 &&
            _rand.nextDouble() < 0.06) {
          final List turnChoices = [v.angle + pi / 2, v.angle - pi / 2]
            ..shuffle(_rand);
          for (final cand in turnChoices) {
            final double tx = v.worldX + cos(cand) * (tileSize * 3.0);
            final double ty = v.worldY + sin(cand) * (tileSize * 3.0);
            final int tc = (tx / tileSize).floor().clamp(1, mapCols - 2);
            final int tr = (ty / tileSize).floor().clamp(1, mapRows - 2);
            if (_isDrivableRoad(worldGrid[tr][tc]) &&
                _isValidLaneForHeading(
                  tx,
                  ty,
                  cand,
                  roadZones: roadZones,
                  worldGrid: worldGrid,
                  mapRows: mapRows,
                  mapCols: mapCols,
                  tileSize: tileSize,
                )) {
              v.angle = cand;
              final Offset alignedTurn = _alignToRoadZone(
                tx,
                ty,
                cand,
                roadZones: roadZones,
                worldGrid: worldGrid,
                mapRows: mapRows,
                mapCols: mapCols,
                tileSize: tileSize,
              );
              final bool newHoriz = cos(cand).abs() > sin(cand).abs();
              final double snapX = newHoriz ? v.worldX : alignedTurn.dx;
              final double snapY = newHoriz ? alignedTurn.dy : v.worldY;
              if (_isDrivableRoad(getTileAtWorld(snapX, snapY))) {
                v.worldX = snapX;
                v.worldY = snapY;
              }
              v.hasTurnedInIntersection = true;
              v.turnCooldown = 2.0;
              break;
            }
          }
        }
      }
      // 7. Move forward and enforce right-hand lane side ONLY when inside an orientation-matched RoadMarkingZone
      final double nextX = (v.worldX + cos(v.angle) * v.speed * dt).clamp(
        tileSize * 0.5,
        (mapCols - 1.5) * tileSize,
      );
      final double nextY = (v.worldY + sin(v.angle) * v.speed * dt).clamp(
        tileSize * 0.5,
        (mapRows - 1.5) * tileSize,
      );
      double finalX = nextX;
      double finalY = nextY;
      final RoadMarkingZone? nextZone = _getRoadZoneAt(
        nextX,
        nextY,
        roadZones,
        strictOrientationHeading: v.angle,
      );
      if (!inRotunda && nextZone != null) {
        final bool alreadyInValidLane = _isValidLaneForHeading(
          nextX,
          nextY,
          v.angle,
          roadZones: roadZones,
          worldGrid: worldGrid,
          mapRows: mapRows,
          mapCols: mapCols,
          tileSize: tileSize,
        );
        if (!alreadyInValidLane) {
          final Offset laneAligned = _alignToRoadZone(
            nextX,
            nextY,
            v.angle,
            roadZones: roadZones,
            worldGrid: worldGrid,
            mapRows: mapRows,
            mapCols: mapCols,
            tileSize: tileSize,
          );
          finalX = laneAligned.dx;
          finalY = laneAligned.dy;
        }
      }
      if (_isDrivableRoad(getTileAtWorld(finalX, finalY)) &&
          !_collidesWithWorldProp(finalX, finalY, worldProps)) {
        v.worldX = finalX;
        v.worldY = finalY;
      } else if (_isDrivableRoad(getTileAtWorld(nextX, nextY)) &&
          !_collidesWithWorldProp(nextX, nextY, worldProps)) {
        v.worldX = nextX;
        v.worldY = nextY;
      } else {
        final Offset? safeRoad = _findNearestDrivableTileCenter(
          v.worldX,
          v.worldY,
          worldGrid: worldGrid,
          mapRows: mapRows,
          mapCols: mapCols,
          tileSize: tileSize,
        );
        if (safeRoad != null &&
            !_collidesWithWorldProp(safeRoad.dx, safeRoad.dy, worldProps)) {
          v.worldX = safeRoad.dx;
          v.worldY = safeRoad.dy;
        }
        v.angle = _snapToCardinal(v.angle + pi / 2);
      }
    }
  }

  bool _collidesWithWorldProp(
    double x,
    double y,
    List<WorldProp> worldProps,
  ) {
    final Rect vehicleRect = Rect.fromCenter(
      center: Offset(x, y),
      width: 32,
      height: 32,
    );
    return worldProps.any(
      (prop) =>
          prop.hasCollision && vehicleRect.overlaps(prop.collisionRect),
    );
  }

  double _snapToCardinal(double angle) {
    final double c = cos(angle);
    final double s = sin(angle);
    if (c.abs() > s.abs()) {
      return c >= 0 ? 0.0 : pi;
    } else {
      return s >= 0 ? pi / 2 : -pi / 2;
    }
  }

  /// Renders the pre-baked 2.5D vehicle sprite with dynamic brake-light glow
  void drawSingleVehicle(
    Canvas canvas, {
    required NpcVehicle vehicle,
    required double x,
    required double baseY,
    required double scale,
    required double playerAngle,
  }) {
    double relAngle = (vehicle.angle - playerAngle) % (2 * pi);
    if (relAngle > pi) relAngle -= 2 * pi;
    if (relAngle < -pi) relAngle += 2 * pi;
    final bool isSideView = relAngle.abs() > 0.65 && relAngle.abs() < 2.45;
    final bool isFacingPlayer = relAngle.abs() >= 2.45;
    final VehicleViewAngle view = isSideView
        ? VehicleViewAngle.side
        : (isFacingPlayer ? VehicleViewAngle.front : VehicleViewAngle.rear);
    final String key = [
      vehicle.colorIndex,
      vehicle.bodyType.index,
      view.index,
    ].join('-');
    final ui.Image? sprite = _vehicleSprites[key];
    final double baseW = isSideView
        ? (vehicle.bodyType == VehicleBodyType.jeepney ? 150.0 : 122.0)
        : (vehicle.bodyType == VehicleBodyType.jeepney ? 88.0 : 80.0);
    final double baseH = vehicle.bodyType == VehicleBodyType.jeepney
        ? 78.0
        : 64.0;
    final double drawW = max(16.0, baseW * scale);
    final double drawH = max(12.0, baseH * scale);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: drawW * 1.05,
        height: max(3.0, 12.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    if (sprite != null) {
      final Rect dstRect = Rect.fromLTWH(
        x - drawW * 0.5,
        baseY - drawH,
        drawW,
        drawH,
      );
      final Rect srcRect = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      if (isSideView && relAngle > 0) {
        canvas.save();
        canvas.translate(x, 0);
        canvas.scale(-1, 1);
        canvas.translate(-x, 0);
        canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
        canvas.restore();
      } else {
        canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
      }
      if (view == VehicleViewAngle.rear && vehicle.speed < 15) {
        final Paint brakeGlow = Paint()
          ..color = const Color(0xFFFF1744).withValues(alpha: 0.85);
        final double glowY = baseY - drawH * 0.34;
        canvas.drawCircle(
          Offset(x - drawW * 0.28, glowY),
          max(2.0, 5.0 * scale),
          brakeGlow,
        );
        canvas.drawCircle(
          Offset(x + drawW * 0.28, glowY),
          max(2.0, 5.0 * scale),
          brakeGlow,
        );
      }
    }
  }
}

double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);
