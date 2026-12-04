import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'driving_game.dart';
import '../coponents/car.dart';
import '../coponents/npc.dart';
import '../coponents/npc_car.dart';
import '../coponents/traffic_light.dart';
import '../coponents/stop_sign.dart';
import '../coponents/speed_limit_sign.dart';
import '../coponents/one_way.dart';
import '../coponents/no_u_turn.dart';
import '../coponents/school_zone.dart';
import '../coponents/pedestrian_crossing.dart';
import '../coponents/scoring_system.dart';
import '../coponents/scenarios.dart';
import '../structures/buildings.dart';
import '../structures/traffic_signs.dart';

enum _RenderItemType { prop, pedestrian, vehicle }

class _RenderItem {
  final double distance;
  final double x;
  final double y;
  final double scale;
  final _RenderItemType type;
  final Object data;

  const _RenderItem({
    required this.distance,
    required this.x,
    required this.y,
    required this.scale,
    required this.type,
    required this.data,
  });
}

class GameRenderer {
  // this sets up the camera perspective which helps for making it pseudo-3d
  static const double horizon =
      0.44; //determines whe ethe sky ends and the ground begins.
  static const double cameraHeight = 118.0; // the camera height from the car
  static const double focalLength =
      290.0; //controls the perspecive and apparent object size
  static const double miniMapSize = 150.0;

  ui.Image? _worldTexture;
  Paint? _worldTexturePaint;
  ui.Picture? _miniMapPicture;

  // Bakes the Tiled layers at the source tile resolution for Mode 7 rendering.
  Future<void> bakeWorldTexture({
    required int mapRows,
    required int mapCols,
    required double texTileSize,
    required Map<String, List<int>> tileLayers,
    required Map<int, TiledTileSprite> tileSprites,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final Paint paint = Paint()
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.none;
    final int cellCount = mapRows * mapCols;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, mapCols * texTileSize, mapRows * texTileSize),
      Paint()..color = const Color(0xFF2DAA2D),
    );

    for (final List<int> layer in tileLayers.values) {
      if (layer.length != cellCount) {
        throw FormatException(
          'Tiled layer has ${layer.length} cells; expected $cellCount.',
        );
      }
      for (int i = 0; i < cellCount; i++) {
        final int gid = layer[i];
        final int tileGid = gid & 0x1FFFFFFF;
        if (tileGid == 0) continue;

        final TiledTileSprite? sprite = tileSprites[tileGid];
        if (sprite == null) {
          throw FormatException('No image found for Tiled GID $tileGid.');
        }

        final double x = (i % mapCols) * texTileSize;
        final double y = (i ~/ mapCols) * texTileSize;
        final Rect dest = Rect.fromLTWH(x, y, texTileSize, texTileSize);
        final bool flipHorizontal = (gid & 0x80000000) != 0;
        final bool flipVertical = (gid & 0x40000000) != 0;
        final bool flipDiagonal = (gid & 0x20000000) != 0;
        if (!flipHorizontal && !flipVertical && !flipDiagonal) {
          canvas.drawImageRect(sprite.image, sprite.sourceRect, dest, paint);
          continue;
        }

        canvas.save();
        canvas.translate(x + texTileSize * 0.5, y + texTileSize * 0.5);
        if (flipDiagonal) {
          canvas.rotate(pi / 2);
        }
        canvas.scale(flipHorizontal ? -1 : 1, flipVertical ? -1 : 1);
        canvas.drawImageRect(
          sprite.image,
          sprite.sourceRect,
          Rect.fromCenter(
            center: Offset.zero,
            width: texTileSize,
            height: texTileSize,
          ),
          paint,
        );
        canvas.restore();
      }
    }

    final picture = recorder.endRecording();
    _worldTexture = await picture.toImage(
      (mapCols * texTileSize).toInt(),
      (mapRows * texTileSize).toInt(),
    );
    _worldTexturePaint = Paint()
      ..filterQuality = FilterQuality.none
      ..shader = ImageShader(
        _worldTexture!,
        TileMode.decal,
        TileMode.decal,
        Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      );
  }

  // Bakes the top-right minimap (excluding trees, lights, and road signs)
  void bakeMiniMap({
    required List<List<TileType>> worldGrid,
    required List<WorldProp> worldProps,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final double cellW = miniMapSize / mapCols;
    final double cellH = miniMapSize / mapRows;
    final Paint tilePaint = Paint();

    for (int r = 0; r < mapRows; r++) {
      for (int c = 0; c < mapCols; c++) {
        final t = worldGrid[r][c];
        if (t == TileType.grass) continue;
        tilePaint.color = (t == TileType.sidewalk)
            ? Colors.grey
            : Colors.white70;
        canvas.drawRect(
          Rect.fromLTWH(c * cellW, r * cellH, cellW + 0.5, cellH + 0.5),
          tilePaint,
        );
      }
    }

    for (final prop in worldProps) {
      if (prop.kind != PropKind.trafficLight &&
          prop.kind != PropKind.stopSign &&
          prop.kind != PropKind.speedLimitSign &&
          prop.kind != PropKind.oneWaySign &&
          prop.kind != PropKind.noUTurnSign &&
          prop.kind != PropKind.schoolZoneSign &&
          prop.kind != PropKind.pedestrianCrossingSign &&
          prop.kind != PropKind.roadSign &&
          prop.kind != PropKind.tree) {
        final double mx = (prop.worldX / (mapCols * tileSize)) * miniMapSize;
        final double my = (prop.worldY / (mapRows * tileSize)) * miniMapSize;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(mx, my), width: 3.5, height: 3.5),
          Paint()..color = const Color(0xFFFF8A65),
        );
      }
    }

    _miniMapPicture = recorder.endRecording();
  }

  /// Master frame renderer called from LTODrivingSim.render()
  void renderFrame(
    Canvas canvas, {
    required double width,
    required double height,
    required PlayerCar playerCar,
    required bool isOffRoad,
    required List<WorldProp> worldProps,
    required Map<PropKind, ui.Image> propSprites,
    required Map<BuildingKind, BuildingSprite> buildingSprites,
    required Map<int, TiledTileSprite> tiledTileSprites,
    required NpcManager npcManager,
    required NpcTrafficManager trafficManager,
    required ScoringSystem scoringSystem,
    required ScenarioManager scenarioManager,
    required double signalTimer,
    required int mapCols,
    required int mapRows,
    required double tileSize,
    required double texTileSize,
  }) {
    drawSky(canvas, width, height);
    drawTexturedMode7Ground(
      canvas,
      width: width,
      height: height,
      playerCar: playerCar,
      tileSize: tileSize,
      texTileSize: texTileSize,
    );
    drawWorldObjects25D(
      canvas,
      width: width,
      height: height,
      playerCar: playerCar,
      worldProps: worldProps,
      propSprites: propSprites,
      buildingSprites: buildingSprites,
      tiledTileSprites: tiledTileSprites,
      npcManager: npcManager,
      trafficManager: trafficManager,
      signalTimer: signalTimer,
    );
    playerCar.render(
      canvas,
      screenWidth: width,
      screenHeight: height,
      isOffRoad: isOffRoad,
    );

    final double hudScale = (width / 1100.0).clamp(0.62, 1.0);

    canvas.save();
    canvas.scale(hudScale, hudScale);
    drawHUD(canvas, playerCar: playerCar, isOffRoad: isOffRoad);
    scoringSystem.renderHUD(canvas, width / hudScale);
    scenarioManager.renderTaskPanel(canvas, width / hudScale);
    canvas.restore();

    drawMiniMap(
      canvas,
      width: width,
      playerCar: playerCar,
      mapCols: mapCols,
      mapRows: mapRows,
      tileSize: tileSize,
      hudScale: hudScale,
    );
  }

  void drawSky(Canvas canvas, double width, double height) {
    final skyPaint = Paint()..color = const Color(0xFF65B8FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height * horizon), skyPaint);
  }

  void drawTexturedMode7Ground(
    Canvas canvas, {
    required double width,
    required double height,
    required PlayerCar playerCar,
    required double tileSize,
    required double texTileSize,
  }) {
    if (_worldTexture == null || _worldTexturePaint == null) return;
    final double horizonY = height * horizon;
    final double groundHeight = height - horizonY;
    canvas.drawRect(
      Rect.fromLTWH(0, horizonY, width, groundHeight),
      Paint()..color = const Color(0xFF2DAA2D),
    );
    const double camFollowDist = 36.0;
    final double camX = playerCar.x - cos(playerCar.angle) * camFollowDist;
    final double camY = playerCar.y - sin(playerCar.angle) * camFollowDist;
    final double cosA = cos(playerCar.angle);
    final double sinA = sin(playerCar.angle);
    final double worldToTex = texTileSize / tileSize;
    const int strips = 160;
    final double stepY = groundHeight / strips;
    final Float32List positions = Float32List(strips * 4 * 2);
    final Float32List texCoords = Float32List(strips * 4 * 2);
    final Uint16List indices = Uint16List(strips * 6);
    int posIdx = 0;
    int texIdx = 0;
    int idxOffset = 0;
    int vertBase = 0;
    final double halfWidth = width * 0.5;
    for (int r = 0; r < strips; r++) {
      final double sy0 = r * stepY + 1.0;
      final double sy1 = (r + 1) * stepY + 1.0;
      final double dist0 = (cameraHeight * focalLength) / sy0;
      final double dist1 = (cameraHeight * focalLength) / sy1;
      final double scale0 = dist0 / focalLength;
      final double scale1 = dist1 / focalLength;
      final double leftOff0 = -halfWidth * scale0;
      final double rightOff0 = halfWidth * scale0;
      final double tlX = (camX + dist0 * cosA - leftOff0 * sinA) * worldToTex;
      final double tlY = (camY + dist0 * sinA + leftOff0 * cosA) * worldToTex;
      final double trX = (camX + dist0 * cosA - rightOff0 * sinA) * worldToTex;
      final double trY = (camY + dist0 * sinA + rightOff0 * cosA) * worldToTex;
      final double leftOff1 = -halfWidth * scale1;
      final double rightOff1 = halfWidth * scale1;
      final double blX = (camX + dist1 * cosA - leftOff1 * sinA) * worldToTex;
      final double blY = (camY + dist1 * sinA + leftOff1 * cosA) * worldToTex;
      final double brX = (camX + dist1 * cosA - rightOff1 * sinA) * worldToTex;
      final double brY = (camY + dist1 * sinA + rightOff1 * cosA) * worldToTex;
      final double y0 = horizonY + sy0;
      final double y1 = horizonY + sy1;
      positions[posIdx++] = 0;
      positions[posIdx++] = y0;
      positions[posIdx++] = width;
      positions[posIdx++] = y0;
      positions[posIdx++] = width;
      positions[posIdx++] = y1;
      positions[posIdx++] = 0;
      positions[posIdx++] = y1;
      texCoords[texIdx++] = tlX;
      texCoords[texIdx++] = tlY;
      texCoords[texIdx++] = trX;
      texCoords[texIdx++] = trY;
      texCoords[texIdx++] = brX;
      texCoords[texIdx++] = brY;
      texCoords[texIdx++] = blX;
      texCoords[texIdx++] = blY;
      indices[idxOffset++] = vertBase;
      indices[idxOffset++] = vertBase + 1;
      indices[idxOffset++] = vertBase + 2;
      indices[idxOffset++] = vertBase;
      indices[idxOffset++] = vertBase + 2;
      indices[idxOffset++] = vertBase + 3;
      vertBase += 4;
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texCoords,
      indices: indices,
    );
    canvas.drawVertices(vertices, BlendMode.srcOver, _worldTexturePaint!);
  }

  void drawWorldObjects25D(
    Canvas canvas, {
    required double width,
    required double height,
    required PlayerCar playerCar,
    required List worldProps,
    required Map<PropKind, ui.Image> propSprites,
    required Map<BuildingKind, BuildingSprite> buildingSprites,
    required Map<int, TiledTileSprite> tiledTileSprites,
    required NpcManager npcManager,
    required NpcTrafficManager trafficManager,
    required double signalTimer,
  }) {
    final double horizonY = height * horizon;
    const double camFollowDist = 36.0;
    final double camX = playerCar.x - cos(playerCar.angle) * camFollowDist;
    final double camY = playerCar.y - sin(playerCar.angle) * camFollowDist;
    final double cosA = cos(playerCar.angle);
    final double sinA = sin(playerCar.angle);
    final List<_RenderItem> renderList = [];
    for (final prop in worldProps) {
      final double dx = prop.worldX - camX;
      final double dy = prop.worldY - camY;
      final double forwardDist = dx * cosA + dy * sinA;
      final double lateralDist = -dx * sinA + dy * cosA;
      if (forwardDist > 20 && forwardDist < 2800) {
        final double sy = (cameraHeight * focalLength) / forwardDist;
        final double screenY = horizonY + sy;
        final double screenX =
            (width * 0.5) + (lateralDist * focalLength) / forwardDist;
        final double scale = focalLength / forwardDist;
        final double drawW = prop.worldWidth * scale;
        if (screenX + drawW > -150 && screenX - drawW < width + 150) {
          renderList.add(
            _RenderItem(
              distance: forwardDist,
              x: screenX,
              y: screenY,
              scale: scale,
              type: _RenderItemType.prop,
              data: prop,
            ),
          );
        }
      }
    }
    for (final npc in npcManager.npcs) {
      final double dx = npc.worldX - camX;
      final double dy = npc.worldY - camY;
      final double forwardDist = dx * cosA + dy * sinA;
      final double lateralDist = -dx * sinA + dy * cosA;
      if (forwardDist > 15 && forwardDist < 2200) {
        final double sy = (cameraHeight * focalLength) / forwardDist;
        final double screenY = horizonY + sy;
        final double screenX =
            (width * 0.5) + (lateralDist * focalLength) / forwardDist;
        final double scale = focalLength / forwardDist;
        if (screenX > -80 && screenX < width + 80) {
          renderList.add(
            _RenderItem(
              distance: forwardDist,
              x: screenX,
              y: screenY,
              scale: scale,
              type: _RenderItemType.pedestrian,
              data: npc,
            ),
          );
        }
      }
    }
    for (final car in trafficManager.vehicles) {
      final double dx = car.worldX - camX;
      final double dy = car.worldY - camY;
      final double forwardDist = dx * cosA + dy * sinA;
      final double lateralDist = -dx * sinA + dy * cosA;
      if (forwardDist > 18 && forwardDist < 2400) {
        final double sy = (cameraHeight * focalLength) / forwardDist;
        final double screenY = horizonY + sy;
        final double screenX =
            (width * 0.5) + (lateralDist * focalLength) / forwardDist;
        final double scale = focalLength / forwardDist;
        if (screenX > -120 && screenX < width + 120) {
          renderList.add(
            _RenderItem(
              distance: forwardDist,
              x: screenX,
              y: screenY,
              scale: scale,
              type: _RenderItemType.vehicle,
              data: car,
            ),
          );
        }
      }
    }
    renderList.sort((a, b) => b.distance.compareTo(a.distance));
    for (final item in renderList) {
      final double x = item.x;
      final double baseY = item.y;
      final double scale = item.scale;
      if (item.type == _RenderItemType.pedestrian) {
        npcManager.drawSingleNpc(
          canvas,
          npc: item.data as PedestrianNpc,
          x: x,
          baseY: baseY,
          scale: scale,
        );
      } else if (item.type == _RenderItemType.vehicle) {
        trafficManager.drawSingleVehicle(
          canvas,
          vehicle: item.data as NpcVehicle,
          x: x,
          baseY: baseY,
          scale: scale,
          playerAngle: playerCar.angle,
        );
      } else {
        final WorldProp prop = item.data as WorldProp;
        final TiledTileSprite? tiledSprite = prop.tiledGid == null
            ? null
            : tiledTileSprites[prop.tiledGid];
        if (prop.kind == PropKind.roadSign &&
            prop.signName != null &&
            tiledSprite != null) {
          SignSpriteSheet.drawSign(
            canvas,
            signName: prop.signName!,
            x: x,
            baseY: baseY,
            scale: scale,
            tileImage: tiledSprite.image,
            tileSourceRect: tiledSprite.sourceRect,
          );
        } else if (tiledSprite != null) {
          final double drawW = prop.worldWidth * scale;
          final double drawH = prop.worldHeight * scale;
          final Rect dstRect = Rect.fromLTWH(
            x - drawW * 0.5,
            baseY - drawH,
            drawW,
            drawH,
          );
          canvas.drawImageRect(
            tiledSprite.image,
            tiledSprite.sourceRect,
            dstRect,
            Paint()..filterQuality = FilterQuality.none,
          );
        } else if (prop.buildingKind != null) {
          final BuildingSprite? bSprite = buildingSprites[prop.buildingKind!];
          if (bSprite != null) {
            final double drawW = prop.worldWidth * scale;
            final double drawH = prop.worldHeight * scale;
            final Rect dstRect = Rect.fromLTWH(
              x - drawW * 0.5,
              baseY - drawH,
              drawW,
              drawH,
            );
            canvas.drawImageRect(bSprite.image, bSprite.src, dstRect, Paint());
          }
        } else if (prop.kind == PropKind.roadSign && prop.signName != null) {
          SignSpriteSheet.drawSign(
            canvas,
            signName: prop.signName!,
            x: x,
            baseY: baseY,
            scale: scale,
          );
        } else if (prop.kind == PropKind.trafficLight) {
          final LightColor activeColor = TrafficLightSystem.getActiveSignal(
            signalTimer,
            isHorizontalRoad: prop.isHorizontalRoad,
          );
          final bool facingPlayer = TrafficLightSystem.isPointingAtPlayer(
            lightX: prop.worldX,
            lightY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
            playerAngle: playerCar.angle,
          );
          TrafficLightSystem.drawTrafficLightPole(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            activeColor: activeColor,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.stopSign) {
          final bool facingPlayer = StopSignComponent.isPointingAtPlayer(
            signX: prop.worldX,
            signY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
          );
          StopSignComponent.drawStopSign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.speedLimitSign) {
          final bool facingPlayer = SpeedLimitSignComponent.isPointingAtPlayer(
            signX: prop.worldX,
            signY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
          );
          SpeedLimitSignComponent.drawSpeedLimitSign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            limitKmh: prop.speedLimit,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.oneWaySign) {
          final bool facingPlayer = OneWaySignComponent.isPointingAtPlayer(
            signX: prop.worldX,
            signY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
          );
          OneWaySignComponent.drawOneWaySign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            pointsRight: prop.oneWayRight,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.noUTurnSign) {
          final bool facingPlayer = NoUTurnSignComponent.isPointingAtPlayer(
            signX: prop.worldX,
            signY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
          );
          NoUTurnSignComponent.drawNoUTurnSign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.schoolZoneSign) {
          final bool facingPlayer = SchoolZoneSignComponent.isPointingAtPlayer(
            signX: prop.worldX,
            signY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
          );
          SchoolZoneSignComponent.drawSchoolZoneSign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            isFacingPlayer: facingPlayer,
          );
        } else if (prop.kind == PropKind.pedestrianCrossingSign) {
          final bool facingPlayer =
              PedestrianCrossingSignComponent.isPointingAtPlayer(
                signX: prop.worldX,
                signY: prop.worldY,
                facingAngle: prop.facingAngle,
                playerX: playerCar.x,
                playerY: playerCar.y,
              );
          PedestrianCrossingSignComponent.drawPedestrianCrossingSign(
            canvas,
            x: x,
            baseY: baseY,
            scale: scale,
            isFacingPlayer: facingPlayer,
          );
        } else {
          final ui.Image? sprite = propSprites[prop.kind];
          if (sprite != null) {
            final double drawW = prop.worldWidth * scale;
            final double drawH = prop.worldHeight * scale;
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(x, baseY),
                width: drawW * 0.9,
                height: max(3.0, drawH * 0.08),
              ),
              Paint()..color = Colors.black.withValues(alpha: 0.25),
            );
            final dstRect = Rect.fromLTWH(
              x - drawW * 0.5,
              baseY - drawH,
              drawW,
              drawH,
            );
            final srcRect = Rect.fromLTWH(
              0,
              0,
              sprite.width.toDouble(),
              sprite.height.toDouble(),
            );
            canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
          }
        }
      }
    }
  }

  void drawHUD(
    Canvas canvas, {
    required PlayerCar playerCar,
    required bool isOffRoad,
  }) {
    final bgRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, 24, 195, 100),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      bgRect,
      Paint()..color = Colors.black.withValues(alpha: 0.65),
    );
    final speedPainter = TextPainter(
      text: TextSpan(
        text: playerCar.displayKmh.toString().padLeft(3, '0'),
        style: TextStyle(
          color: isOffRoad ? Colors.orangeAccent : Colors.white,
          fontSize: 36,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    speedPainter.paint(canvas, const Offset(38, 30));
    final gearPainter = TextPainter(
      text: TextSpan(
        text: '${playerCar.currentGear} • KM/H',
        style: const TextStyle(
          color: Colors.greenAccent,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    gearPainter.paint(canvas, const Offset(115, 44));
    // Dedicated R + 1..6 Gear Strip (current gear always lit up green)
    const List gearLabels = ['R', '1', '2', '3', '4', '5', '6'];
    for (int g = 0; g < gearLabels.length; g++) {
      final bool isSelected = playerCar.gear == g;
      final double gx = 34.0 + g * 25.0;
      const double gy = 74.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(gx, gy, 21, 18),
          const Radius.circular(4),
        ),
        Paint()..color = isSelected ? Colors.greenAccent : Colors.white12,
      );
      final gPainter = TextPainter(
        text: TextSpan(
          text: gearLabels[g],
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      gPainter.paint(canvas, Offset(gx + (21 - gPainter.width) / 2, gy + 2));
    }
  }

  void drawMiniMap(
    Canvas canvas, {
    required double width,
    required PlayerCar playerCar,
    required int mapCols,
    required int mapRows,
    required double tileSize,
    double hudScale = 1.0,
  }) {
    final double mapDim = miniMapSize * hudScale;
    final double margin = 16.0 * hudScale;
    final double left = width - mapDim - margin;
    final double top = margin;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left - 4, top - 4, mapDim + 8, mapDim + 8),
        const Radius.circular(10),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.7),
    );
    if (_miniMapPicture != null) {
      canvas.save();
      canvas.translate(left, top);
      canvas.scale(hudScale, hudScale);
      canvas.drawPicture(_miniMapPicture!);
      canvas.restore();
    }
    final double px = left + (playerCar.x / (mapCols * tileSize)) * mapDim;
    final double py = top + (playerCar.y / (mapRows * tileSize)) * mapDim;
    canvas.drawCircle(Offset(px, py), 3.5, Paint()..color = Colors.redAccent);
    canvas.drawLine(
      Offset(px, py),
      Offset(px + cos(playerCar.angle) * 9, py + sin(playerCar.angle) * 9),
      Paint()
        ..color = Colors.yellowAccent
        ..strokeWidth = 2,
    );
  }
}
