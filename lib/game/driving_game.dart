import 'dart:math';
import 'dart:ui' as ui;

// Renderer
import 'rendering.dart';

// Scenario Manager
import '../coponents/scenarios.dart';

// Scoring system
import '../coponents/scoring_system.dart';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

// structures
import '../structures/buildings.dart';
import '../structures/houses.dart';
import '../structures/shops.dart';
import '../coponents/car.dart';
import '../coponents/npc.dart';
import '../coponents/npc_car.dart';

//this inherits functionalities inside FlameGame (e.g. Updating the game,Rendering Objects, managing components, handling the game lifecycle)
class Pseudo3DTiledSimulator extends FlameGame
    with HasKeyboardHandlerComponents {
  late final LTODrivingSim drivingSim;
  //with HasKeyboardHandlerComponents is a mixin that allows a class to acquire additional functionability without inheriting from other class.
  // It enables keyboard-handler support for game components. Basically it tell it to listn for keyboard presses.
  @override
  Future<void> onLoad() async {
    //onload is a lifecycle method called it runs once and adds the actual world into the game.
    drivingSim = LTODrivingSim();
    add(drivingSim);
  }

  void resetExam() {
    overlays.remove('ExamResultOverlay');
    drivingSim.resetExam();
  }
}

//We used enum to define a fixed set of values to prevent typos like "asphlat"
//Its a strict list of ground types. The game needs to distinguish between defferent map surfaces
//The code will later check these values to determine vehichle behavior and other placements.
enum TileType {
  grass,
  asphalt,
  centerLineH,
  centerLineV,
  laneLineH,
  laneLineV,
  intersection,
  crosswalkH,
  crosswalkV,
  sidewalk,
}

//Same here. It Identifies objects placed in the game
enum PropKind {
  // components
  trafficLight,
  stopSign,
  speedLimitSign,
  oneWaySign,
  noUTurnSign,
  schoolZoneSign,
  pedestrianCrossingSign,

  // stuctures
  house,
  shop,
  apartment,
  hospital,
  school,
  schoolSmall,
  hotel,
  tree,
}

//This is a container holding the exact world X & Y coordinates, size, and type of a signle building, tree or traffic light.
//later to be called when placing structures. (reusable)
class WorldProp {
  final double worldX; //Horizontal Posiiton of an object
  final double worldY; //Vertical Posiiton of an object
  final PropKind kind; //Type of Object
  final double worldWidth; //Object's world width
  final double worldHeight; //Object's world height
  final bool isHorizontalRoad;
  final double facingAngle; // Direction the signal bulbs face (in radians)
  final int speedLimit; // Used by speedLimitSign (e.g., 30, 40, 60)
  final bool
  oneWayRight; // Used by oneWaySign (true = right arrow, false = left arrow)

  WorldProp({
    required this.worldX,
    required this.worldY,
    required this.kind,
    required this.worldWidth,
    required this.worldHeight,
    this.isHorizontalRoad = true,
    this.facingAngle = 0.0,
    this.speedLimit = 40,
    this.oneWayRight = true,
  });
}

class RoadMarkingZone {
  final Rect bounds;
  final bool isHorizontal;
  final bool isTwoWay;
  final bool allowLaneChange;
  final bool allowOvertake;
  final double? oneWayAngle; // Non-null only for one-way white_* zones

  const RoadMarkingZone({
    required this.bounds,
    required this.isHorizontal,
    required this.isTwoWay,
    required this.allowLaneChange,
    required this.allowOvertake,
    this.oneWayAngle,
  });
}

//Responsible for the actual game. Also uses KeyboardHandler to recieve keyboard input (With the Help of AI)
//It extends PositionComponent meaning it is a flame component that has a position, size and other component-related functionality
class LTODrivingSim extends PositionComponent with KeyboardHandler {
  // defines the map of the game
  static const double tileSize =
      64.0; //each tile occupies 64x64 units in the world.
  static const double texTileSize = 32.0; //Each tile is represented by a 32x32 texture when creating the ground image

  //num of columns and rows
  int mapCols = 120;
  int mapRows = 120;

  late List<List<TileType>> worldGrid;
  //Stores the actual tile information
  //It's a 2D list, each cell represents one tile
  //By accessing it with worldGrid[row][column] using a for loop, you can set each tile to be grass, aspahlt, intersection, etc.

  final List<WorldProp> worldProps =
      []; //stores the objects placed in the game.
  final Map<PropKind, ui.Image> _propSprites =
      {}; //stores the visual image or sprite of that object

  final GameRenderer _renderer = GameRenderer(); // imported from rendering.dart
  final PlayerCar playerCar = PlayerCar(); // imported from the car.dart
  final NpcManager _npcManager = NpcManager(); //imported from the npc.dart
  final NpcTrafficManager _trafficManager = NpcTrafficManager();
  final ScoringSystem scoringSystem = ScoringSystem();
  final ScenarioManager scenarioManager = ScenarioManager();
  final Map<String, Rect> scenarioZones = {};
  final List<RoadMarkingZone> roadZones = [];

  double _signalTimer = 0.0; //tracks the elapse time for the traffic light

  //This runs setup steps in order when LTODrivingSim is loaded
  @override
  Future<void> onLoad() async {
    await playerCar.bakeCarSprite(); //prepares the player's car sprite
    await _loadStructureSprites(); //loads the images for the structures
    await _npcManager.bakeWalkingSprites(); //prepares pedestrian graphics
    await _trafficManager.bakeVehicleSprites(); //prepares AI vehicle sprites
    await loadTiledMap(); //read the tiled map and converts its information into the game's internal grid
    await _renderer.bakeWorldTexture(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      texTileSize: texTileSize,
    ); //creates the ground texture used by the psuedo-3d rendering system
    _renderer.bakeMiniMap(
      worldGrid: worldGrid,
      worldProps: worldProps,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
    ); //creates minimap image.
    scenarioManager.startNewExam(scoringSystem, scenarioZones);
  }

  void resetExam() {
    _signalTimer = 0.0;
    playerCar.spawnOnRoad(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
    );
    _trafficManager.spawnTraffic(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      playerX: playerCar.x,
      playerY: playerCar.y,
      count: 50,
      roadZones: roadZones,
    );
    scenarioManager.startNewExam(scoringSystem, scenarioZones);
  }

  //this function obtains the graphics for the structures
  //For example in the line 125, It will store the created visual image of the house from HouseSpirtes dart file and stores it in the sprite dictionary under the key PropKind.house
  //This will be useful later when rendering the game, the code retrieves the correct image based on the object's type
  Future<void> _loadStructureSprites() async {
    _propSprites[PropKind.house] = await HouseSprites.createClassicHouse();
    _propSprites[PropKind.tree] = await HouseSprites.createTree();
    _propSprites[PropKind.shop] = await ShopSprites.createCornerShop();
    _propSprites[PropKind.apartment] = await BuildingSprites.createApartment();
    _propSprites[PropKind.hospital] = await BuildingSprites.createHospital();
    _propSprites[PropKind.school] = await BuildingSprites.createSchool();
    _propSprites[PropKind.schoolSmall] =
        await BuildingSprites.createSmallSchool();
    _propSprites[PropKind.hotel] = await BuildingSprites.createHotel();
  }

  //This function will help the code convert the tiled map into something that flutter will understand
  Future<void> loadTiledMap() async {
    final String tmxString = await rootBundle.loadString(
      'assets/tiles/city_map.tmx',
    ); //The .tmx file is an XML-based map format and flutter loads that text asset from asset and reads it as text (loadString)
    final XmlDocument document = XmlDocument.parse(
      tmxString,
    ); //this converts the text into an XML Document that drt can inspect
    final XmlElement mapElement = document
        .findElements('map')
        .first; //finds the map element inside the XML docu
    mapCols = int.parse(mapElement.getAttribute('width')!);
    mapRows = int.parse(mapElement.getAttribute('height')!);

    //creates the 2D array.
    //It will initially fills every cell with grass. Then, later will be repalcing with actual tiles.
    worldGrid = List.generate(
      mapRows,
      (_) => List.filled(mapCols, TileType.grass),
    );

    // Collect all tileset firstgids in descending order so we can convert
    // any tileset's GID back to its 1-based local tile index (1..11)
    final List<int> firstGids =
        mapElement
            .findElements('tileset')
            .map((ts) => int.tryParse(ts.getAttribute('firstgid') ?? '1') ?? 1)
            .toList()
          ..sort((a, b) => b.compareTo(a));

    final XmlElement layerElement = mapElement.findElements('layer').first;
    final XmlElement dataElement = layerElement.findElements('data').first;
    final String csvText = dataElement.innerText.trim(); //trims it first
    final List<int> gids = csvText
        .split(',')
        .map((s) => int.tryParse(s.trim()) ?? 0) //then removes unnecessary spaces, and converts text into integers (uses 0 if conversion fails)
        .toList();
    // Then it will convert the GIDs into TileTypes using this nested loop
    // outer loop goes through every row, and inner loop goes through each cols
    for (int r = 0; r < mapRows; r++) {
      for (int c = 0; c < mapCols; c++) {
        final int index = r * mapCols + c;
        if (index < gids.length) {
          final int fullGid = gids[index];
          final bool isRotated90 = (fullGid & 0x20000000) != 0;
          final int rawGid = fullGid & 0x1FFFFFFF;

          // Normalize rawGid to 1-based local tile index regardless of tileset order
          int localTileId = rawGid;
          for (final fg in firstGids) {
            if (rawGid >= fg) {
              localTileId = (rawGid - fg) + 1;
              break;
            }
          }
          TileType type = _mapTileGidToType(localTileId);
          if (isRotated90) {
            if (type == TileType.crosswalkV) type = TileType.crosswalkH;
            if (type == TileType.centerLineV) type = TileType.centerLineH;
            if (type == TileType.laneLineV) type = TileType.laneLineH;
          }
          worldGrid[r][c] = type;
        }
      }
    }
    // After the map is read, this reads custom objects placed in tiled
    // if no custom buildings were found, it will automatically generate structures
    final bool hasCustomBuildings = _loadPropsFromTiledObjects(mapElement);
    if (!hasCustomBuildings) {
      _autoPopulateBuildingsAndTrees();
    }
    // Tells NPCManager from npc.dart to spawn pedestrians using the sidewalk info
    _npcManager.spawnOnSidewalks(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      count: 45,
    );
    // Tells the playerCar from car.dart to spawn the car on the road
    playerCar.spawnOnRoad(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
    );
    _trafficManager.spawnTraffic(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      playerX: playerCar.x,
      playerY: playerCar.y,
      count: 50,
      roadZones: roadZones,
    );
  }

  /// Helper to parse sign/light facing direction from Tiled rotation or name suffix (_n, _s, _e, _w)
  double _parseTiledFacingAngle(XmlElement obj, String rawType) {
    final double tiledRotDeg =
        double.tryParse(obj.getAttribute('rotation') ?? '0') ?? 0.0;
    if (tiledRotDeg != 0.0) {
      return tiledRotDeg * pi / 180.0;
    }
    if (rawType.endsWith('_n')) return -pi / 2; // Faces North (up)
    if (rawType.endsWith('_s')) return pi / 2; // Faces South (down)
    if (rawType.endsWith('_w')) return pi; // Faces West (left)
    if (rawType.endsWith('_e')) return 0.0; // Faces East (right)
    return pi / 2; // Default: faces South
  }

  // This function checks the object layer of tiled map.
  // It loops through objects and examines their type or class
  bool _loadPropsFromTiledObjects(XmlElement mapElement) {
    bool foundBuildings = false;
    for (final group in mapElement.findElements('objectgroup')) {
      for (final obj in group.findElements('object')) {
        final String rawType =
            (obj.getAttribute('type') ?? obj.getAttribute('name') ?? '')
                .toLowerCase();
        final double ox = double.tryParse(obj.getAttribute('x') ?? '0') ?? 0;
        final double oy = double.tryParse(obj.getAttribute('y') ?? '0') ?? 0;
        final double ow =
            double.tryParse(obj.getAttribute('width') ?? '0') ?? 0;
        final double oh =
            double.tryParse(obj.getAttribute('height') ?? '0') ?? 0;
        final double centerX = ox + ow * 0.5;
        final double centerY = oy + oh * 0.5;
        if (rawType.contains('house')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.house,
              worldWidth: 260,
              worldHeight: 220,
            ),
          );
        } else if (rawType.contains('shop') || rawType.contains('store')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.shop,
              worldWidth: 300,
              worldHeight: 210,
            ),
          );
        } else if (rawType.contains('hospital')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.hospital,
              worldWidth: 580,
              worldHeight: 340,
            ),
          );
        } else if (rawType.contains('school_small') ||
            rawType.contains('small_school')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.schoolSmall,
              worldWidth: 280,
              worldHeight: 210,
            ),
          );
        } else if (rawType.contains('big_school')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.school,
              worldWidth: 340,
              worldHeight: 390,
            ),
          );
        } else if (rawType.contains('hotel')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.hotel,
              worldWidth: 360,
              worldHeight: 520,
            ),
          );
        } else if (rawType.contains('apartment') ||
            rawType.contains('building')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.apartment,
              worldWidth: 320,
              worldHeight: 380,
            ),
          );
        } else if (rawType.contains('tree')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.tree,
              worldWidth: 140,
              worldHeight: 180,
            ),
          );
        } else if (rawType.startsWith('traffic_light')) {
          final double angle = _parseTiledFacingAngle(obj, rawType);
          final bool isHorizontal = cos(angle).abs() > sin(angle).abs();
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.trafficLight,
              worldWidth: 24,
              worldHeight: 155,
              isHorizontalRoad: isHorizontal,
              facingAngle: angle,
            ),
          );
        } else if (rawType.startsWith('stop_sign')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.stopSign,
              worldWidth: 44,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (rawType.startsWith('speed_limit')) {
          final RegExpMatch? match = RegExp(r'(\d+)').firstMatch(rawType);
          final int parsedLimit = match != null
              ? int.parse(match.group(1)!)
              : 40;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.speedLimitSign,
              worldWidth: 42,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
              speedLimit: parsedLimit,
            ),
          );
        } else if (rawType.startsWith('one_way')) {
          final bool pointsRight = !rawType.contains('left');
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.oneWaySign,
              worldWidth: 52,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
              oneWayRight: pointsRight,
            ),
          );
        } else if (rawType.startsWith('no_u_turn')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.noUTurnSign,
              worldWidth: 42,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (rawType.startsWith('school_zone')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.schoolZoneSign,
              worldWidth: 46,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (rawType.startsWith('pedestrian_crossing') ||
            rawType.startsWith('ped_crossing')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.pedestrianCrossingSign,
              worldWidth: 46,
              worldHeight: 135,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (rawType.startsWith('zone')) {
          final String normalizedZone = rawType.replaceAll(
            'rotounda',
            'rotunda',
          );
          final polygonElements = obj.findElements('polygon');
          if (polygonElements.isNotEmpty) {
            final String pointsStr =
                polygonElements.first.getAttribute('points') ?? '';
            double minX = double.infinity;
            double minY = double.infinity;
            double maxX = double.negativeInfinity;
            double maxY = double.negativeInfinity;
            for (final pair in pointsStr.trim().split(' ')) {
              final coords = pair.split(',');
              if (coords.length == 2) {
                final double px = ox + (double.tryParse(coords[0]) ?? 0);
                final double py = oy + (double.tryParse(coords[1]) ?? 0);
                if (px < minX) minX = px;
                if (py < minY) minY = py;
                if (px > maxX) maxX = px;
                if (py > maxY) maxY = py;
              }
            }
            if (minX.isFinite && minY.isFinite) {
              scenarioZones[normalizedZone] = Rect.fromLTRB(
                minX,
                minY,
                maxX,
                maxY,
              );
            }
          } else {
            scenarioZones[normalizedZone] = Rect.fromLTWH(ox, oy, ow, oh);
          }
        } else if (rawType.startsWith('yellow_') ||
            rawType.startsWith('two_way_') ||
            rawType.startsWith('white_')) {
          final Rect zoneRect = Rect.fromLTWH(ox, oy, ow, oh);
          final bool isHorizontal =
              rawType.contains('_h') || (!rawType.contains('_v') && ow >= oh);
          final bool isTwoWay =
              rawType.startsWith('yellow_') || rawType.startsWith('two_way_');
          final bool isBroken = rawType.contains('broken');
          final bool isDoubleSolid = rawType.contains('double');

          double? oneWayAngle;
          if (!isTwoWay) {
            if (rawType.endsWith('_e')) oneWayAngle = 0.0;
            if (rawType.endsWith('_w')) oneWayAngle = pi;
            if (rawType.endsWith('_s')) oneWayAngle = pi / 2;
            if (rawType.endsWith('_n')) oneWayAngle = -pi / 2;
          }

          roadZones.add(
            RoadMarkingZone(
              bounds: zoneRect,
              isHorizontal: isHorizontal,
              isTwoWay: isTwoWay,
              allowLaneChange: isBroken,
              allowOvertake: isTwoWay && isBroken && !isDoubleSolid,
              oneWayAngle: oneWayAngle,
            ),
          );
        }

      }
    }
    return foundBuildings;
  }

  // It automatically generates buildings and trees if no custom buildings are found in Tiled
  void _autoPopulateBuildingsAndTrees() {
    final rand = Random(42);
    for (int r = 5; r < mapRows - 5; r += 7) {
      for (int c = 5; c < mapCols - 5; c += 7) {
        bool clearGrass = true;
        for (int dr = -2; dr <= 2; dr++) {
          for (int dc = -2; dc <= 2; dc++) {
            if (worldGrid[r + dr][c + dc] != TileType.grass) {
              clearGrass = false;
              break;
            }
          }
          if (!clearGrass) break;
        }
        if (!clearGrass) continue;
        final double wx = c * tileSize + tileSize * 0.5;
        final double wy = r * tileSize + tileSize * 0.5;
        final int roll = rand.nextInt(13);
        if (roll < 3) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.house,
              worldWidth: 260,
              worldHeight: 220,
            ),
          );
        } else if (roll < 5) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.shop,
              worldWidth: 300,
              worldHeight: 210,
            ),
          );
        } else if (roll == 5) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.hospital,
              worldWidth: 580,
              worldHeight: 340,
            ),
          );
        } else if (roll == 6) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.school,
              worldWidth: 340,
              worldHeight: 390,
            ),
          );
        } else if (roll == 7) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.schoolSmall,
              worldWidth: 280,
              worldHeight: 210,
            ),
          );
        } else if (roll == 8) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.hotel,
              worldWidth: 360,
              worldHeight: 520,
            ),
          );
        } else if (roll == 9) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.apartment,
              worldWidth: 320,
              worldHeight: 380,
            ),
          );
        } else {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.tree,
              worldWidth: 140,
              worldHeight: 180,
            ),
          );
        }
      }
    }
  }

  // Maps Tiled GID to TileType
  TileType _mapTileGidToType(int localId) {
    switch (localId) {
      case 1:
        return TileType.grass;
      case 2:
      case 5:
        return TileType.asphalt;
      case 3:
        return TileType.centerLineV;
      case 4:
        return TileType.centerLineH;
      case 6:
        return TileType.crosswalkV;
      case 7:
        return TileType.sidewalk;
      case 8:
      case 9:
        return TileType.laneLineV;
      case 10:
      case 11:
        return TileType.laneLineH;
      default:
        return TileType.grass;
    }
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    return playerCar.handleKeyEvent(keysPressed);
  }

  TileType getTileAtWorld(double wx, double wy) {
    final int col = (wx / tileSize).floor();
    final int row = (wy / tileSize).floor();
    if (row < 0 || row >= mapRows || col < 0 || col >= mapCols) {
      return TileType.grass;
    }
    return worldGrid[row][col];
  }

  bool get isOffRoad {
    final tile = getTileAtWorld(playerCar.x, playerCar.y);
    return tile == TileType.grass || tile == TileType.sidewalk;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (scenarioManager.isExamFinished) return;
    final double safeDt = dt.clamp(0.0, 0.05);
    _signalTimer += safeDt;
    _npcManager.update(
      safeDt,
      getTileAtWorld: getTileAtWorld,
      signalTimer: _signalTimer,
    );
    playerCar.update(
      safeDt,
      isOffRoad: isOffRoad,
      worldProps: worldProps,
      mapCols: mapCols,
      mapRows: mapRows,
      tileSize: tileSize,
    );
    final Rect playerRect = Rect.fromCenter(
      center: Offset(playerCar.x, playerCar.y),
      width: 36,
      height: 36,
    );
    scenarioManager.update(
      safeDt,
      playerCarRect: playerRect,
      scenarioZones: scenarioZones,
      scoringSystem: scoringSystem,
    );
    scoringSystem.update(
      safeDt,
      playerCar: playerCar,
      worldProps: worldProps,
      npcs: _npcManager.npcs,
      signalTimer: _signalTimer,
      isOffRoad: isOffRoad,
      getTileAtWorld: getTileAtWorld,
      scenarioZones: scenarioZones,
      activeScenarioId: scenarioManager.isInActiveZone
          ? scenarioManager.currentQuest?.scenario.id
          : null,
      roadZones: roadZones,
    );
    _trafficManager.update(
      safeDt,
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      getTileAtWorld: getTileAtWorld,
      worldProps: worldProps,
      scenarioZones: scenarioZones,
      signalTimer: _signalTimer,
      playerX: playerCar.x,
      playerY: playerCar.y,
      pedestrians: _npcManager.npcs,
      roadZones: roadZones,
    );

    if (scenarioManager.isExamFinished) {
      findGame()?.overlays.add('ExamResultOverlay');
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final width = findGame()!.size.x;
    final height = findGame()!.size.y;
    _renderer.renderFrame(
      canvas,
      width: width,
      height: height,
      playerCar: playerCar,
      isOffRoad: isOffRoad,
      worldProps: worldProps,
      propSprites: _propSprites,
      npcManager: _npcManager,
      trafficManager: _trafficManager,
      scoringSystem: scoringSystem,
      scenarioManager: scenarioManager,
      signalTimer: _signalTimer,
      mapCols: mapCols,
      mapRows: mapRows,
      tileSize: tileSize,
      texTileSize: texTileSize,
    );
  }
}
