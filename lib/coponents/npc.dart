import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/driving_game.dart';
import 'traffic_light.dart';

class PedestrianNpc {
  double worldX;
  double worldY;
  double angle;
  double walkSpeed;
  double animTimer;
  final int outfitIndex;

  PedestrianNpc({
    required this.worldX,
    required this.worldY,
    required this.angle,
    this.walkSpeed = 42.0,
    this.animTimer = 0.0,
    required this.outfitIndex,
  });
}

class NpcManager {
  final List<PedestrianNpc> npcs = [];
  final List<List<ui.Image>> _npcSprites = [];
  final Random _rand = Random();

  /// Pre-renders 4 colorful pedestrian outfits with 2 walking frames each
  Future<void> bakeWalkingSprites() async {
    if (_npcSprites.isNotEmpty) return;

    final shirtColors = [
      const Color(0xFFE53935),
      const Color(0xFF1E88E5),
      const Color(0xFFFDD835),
      const Color(0xFF8E24AA),
    ];
    final pantsColors = [
      const Color(0xFF263238),
      const Color(0xFF1A237E),
      const Color(0xFF3E2723),
      const Color(0xFF37474F),
    ];

    for (int i = 0; i < shirtColors.length; i++) {
      final frame0 = await _createSingleNpcFrame(
        shirtColors[i],
        pantsColors[i],
        stepLeft: true,
      );
      final frame1 = await _createSingleNpcFrame(
        shirtColors[i],
        pantsColors[i],
        stepLeft: false,
      );
      _npcSprites.add([frame0, frame1]);
    }
  }

  Future<ui.Image> _createSingleNpcFrame(
    Color shirtColor,
    Color pantsColor, {
    required bool stepLeft,
  }) async {
    const double w = 64;
    const double h = 110;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final legPaint = Paint()..color = pantsColor;
    final double leftLegHeight = stepLeft ? 34.0 : 42.0;
    final double rightLegHeight = stepLeft ? 42.0 : 34.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(20, 64, 10, leftLegHeight),
        const Radius.circular(4),
      ),
      legPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(34, 64, 10, rightLegHeight),
        const Radius.circular(4),
      ),
      legPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 32, 28, 36),
        const Radius.circular(6),
      ),
      Paint()..color = shirtColor,
    );

    final armPaint = Paint()..color = const Color(0xFFFFCC80);
    final double leftArmY = stepLeft ? 38.0 : 32.0;
    final double rightArmY = stepLeft ? 32.0 : 38.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10, leftArmY, 7, 26),
        const Radius.circular(3),
      ),
      armPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(47, rightArmY, 7, 26),
        const Radius.circular(3),
      ),
      armPaint,
    );

    canvas.drawCircle(
      const Offset(32, 18),
      12,
      Paint()..color = const Color(0xFFFFCC80),
    );
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(32, 16), radius: 12.5),
      pi,
      pi,
      true,
      Paint()..color = const Color(0xFF3E2723),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  /// Spawns random walking pedestrians onto sidewalk tiles
  void spawnOnSidewalks({
    required List<List<TileType>> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required int count,
    required List<WorldProp> worldProps,
  }) {
    npcs.clear();
    if (_npcSprites.isEmpty) return;

    final rand = Random(99);
    final List<Point<int>> sidewalkTiles = [];
    for (int r = 2; r < mapRows - 2; r++) {
      for (int c = 2; c < mapCols - 2; c++) {
        if (worldGrid[r][c] == TileType.sidewalk) {
          final Offset spawnPoint = Offset(
            c * tileSize + tileSize * 0.5,
            r * tileSize + tileSize * 0.5,
          );
          final Rect pedestrianRect = Rect.fromCenter(
            center: spawnPoint,
            width: 18,
            height: 18,
          );
          final bool blocked = worldProps.any(
            (prop) =>
                prop.hasCollision && pedestrianRect.overlaps(prop.collisionRect),
          );
          if (!blocked) sidewalkTiles.add(Point(c, r));
        }
      }
    }
    if (sidewalkTiles.isEmpty) return;

    final cardinalAngles = [0.0, pi / 2, pi, -pi / 2];
    for (int i = 0; i < count; i++) {
      final tile = sidewalkTiles[rand.nextInt(sidewalkTiles.length)];
      npcs.add(
        PedestrianNpc(
          worldX: tile.x * tileSize + tileSize * 0.5,
          worldY: tile.y * tileSize + tileSize * 0.5,
          angle: cardinalAngles[rand.nextInt(cardinalAngles.length)],
          walkSpeed: 36.0 + rand.nextDouble() * 18.0,
          animTimer: rand.nextDouble() * 2.0,
          outfitIndex: rand.nextInt(_npcSprites.length),
        ),
      );
    }
  }

  /// Updates pedestrian positions and ensures they wait for red car lights at crosswalks
  void update(
    double dt, {
    required TileType Function(double wx, double wy) getTileAtWorld,
    required double signalTimer,
    required List<WorldProp> worldProps,
  }) {
    bool isBlocked(double x, double y) {
      final Rect pedestrianRect = Rect.fromCenter(
        center: Offset(x, y),
        width: 18,
        height: 18,
      );
      return worldProps.any(
        (prop) =>
            prop.hasCollision && pedestrianRect.overlaps(prop.collisionRect),
      );
    }

    for (final npc in npcs) {
      final double lookAheadX = npc.worldX + cos(npc.angle) * 26.0;
      final double lookAheadY = npc.worldY + sin(npc.angle) * 26.0;
      final TileType currentTile = getTileAtWorld(npc.worldX, npc.worldY);
      final TileType nextTile = getTileAtWorld(lookAheadX, lookAheadY);
      final bool nextIsCrosswalk =
          nextTile == TileType.crosswalkH || nextTile == TileType.crosswalkV;
      final bool currentIsCrosswalk =
          currentTile == TileType.crosswalkH ||
          currentTile == TileType.crosswalkV;
      final bool nextIsWalkable =
          (nextTile == TileType.sidewalk || nextIsCrosswalk) &&
          !isBlocked(lookAheadX, lookAheadY);

      // Walking North/South crosses a Horizontal road; walking East/West crosses a Vertical road
      final bool crossingHorizontalRoad =
          sin(npc.angle).abs() > cos(npc.angle).abs();
      final LightColor roadSignal = TrafficLightSystem.getActiveSignal(
        signalTimer,
        isHorizontalRoad: crossingHorizontalRoad,
      );

      // Wait on the sidewalk until the road they are about to cross has a RED light
      if (currentTile == TileType.sidewalk &&
          nextIsCrosswalk &&
          roadSignal != LightColor.red) {
        continue;
      }

      if (!nextIsWalkable ||
          (!currentIsCrosswalk && _rand.nextDouble() < 0.004)) {
        final int firstCandidate = _rand.nextInt(3);
        bool turned = false;
        for (int i = 0; i < 3; i++) {
          final int candidate = (firstCandidate + i) % 3;
          final double candAngle = candidate == 0
              ? npc.angle + pi / 2
              : candidate == 1
              ? npc.angle - pi / 2
              : npc.angle + pi;
          final double testX = npc.worldX + cos(candAngle) * 28.0;
          final double testY = npc.worldY + sin(candAngle) * 28.0;
          final TileType t = getTileAtWorld(testX, testY);
          if ((t == TileType.sidewalk ||
                  t == TileType.crosswalkH ||
                  t == TileType.crosswalkV) &&
              !isBlocked(testX, testY)) {
            npc.angle = candAngle;
            turned = true;
            break;
          }
        }
        if (!turned) {
          npc.angle += pi;
        }
      } else {
        // Hurry slightly if already inside a crosswalk when the light turns green/yellow
        final double speedMult =
            (currentIsCrosswalk && roadSignal != LightColor.red) ? 1.45 : 1.0;
        npc.worldX += cos(npc.angle) * npc.walkSpeed * speedMult * dt;
        npc.worldY += sin(npc.angle) * npc.walkSpeed * speedMult * dt;
        npc.animTimer += dt * 6.0 * speedMult;
      }
    }
  }

  /// Draws a single 2.5D projected pedestrian NPC
  void drawSingleNpc(
    Canvas canvas, {
    required PedestrianNpc npc,
    required double x,
    required double baseY,
    required double scale,
  }) {
    if (_npcSprites.isEmpty) return;
    final int frame = npc.animTimer.floor() % 2;
    final ui.Image sprite = _npcSprites[npc.outfitIndex][frame];
    const double npcWorldW = 40.0;
    const double npcWorldH = 68.0;
    final double drawW = npcWorldW * scale;
    final double drawH = npcWorldH * scale;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: drawW * 0.75,
        height: max(2.0, drawH * 0.1),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    final dstRect = Rect.fromLTWH(x - drawW * 0.5, baseY - drawH, drawW, drawH);
    final srcRect = Rect.fromLTWH(
      0,
      0,
      sprite.width.toDouble(),
      sprite.height.toDouble(),
    );
    canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
  }
}
