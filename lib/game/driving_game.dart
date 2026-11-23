import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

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
import '../coponents/traffic_light.dart';

// components
import '../coponents/stop_sign.dart';
import '../coponents/speed_limit_sign.dart';
import '../coponents/one_way.dart';
import '../coponents/no_u_turn.dart';
import '../coponents/school_zone.dart';
import '../coponents/pedestrian_crossing.dart';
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
  final bool oneWayRight; // Used by oneWaySign (true = right arrow, false = left arrow)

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

  final PlayerCar playerCar = PlayerCar(); // imported from the car.dart
  final NpcManager _npcManager = NpcManager(); //imported from the npc.dart
    final NpcTrafficManager _trafficManager = NpcTrafficManager();
  final ScoringSystem scoringSystem = ScoringSystem();
  final ScenarioManager scenarioManager = ScenarioManager();
  final Map<String, Rect> scenarioZones = {};

  double _signalTimer = 0.0; //tracks the elapse time for the traffic light

  ui.Image? _worldTexture;
  ui.Picture? _miniMapPicture;
  static const double miniMapSize = 150.0;

  // this sets up the camera perspective which helps for making it pseudo-3d
  static const double horizon =
      0.44; //determines whe ethe sky ends and the ground begins.
  static const double cameraHeight = 118.0; // the camera height from the car
  static const double focalLength =
      290.0; //controls the perspecive and apparent object size



  //This runs 5 setup steps in order when LTODrivingSim is loaded
  @override
  Future<void> onLoad() async {
    await playerCar.bakeCarSprite(); //prepares the player's car sprite
    await _loadStructureSprites(); //loads the images for the structures
    await _npcManager.bakeWalkingSprites(); //prepares pedestrian graphics
    await _trafficManager.bakeVehicleSprites();
    await loadTiledMap(); //read the tiled map and converts its information into the game's internal grid
    await _bakeWorldTexture(); //creates the ground texture used by the psuedo-3d rendering system
    _bakeMiniMap(); //creates minimap image.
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

    // Tells NPCManager from npc.dart to spawn 35 pedestrians using the sidewalk info
    _npcManager.spawnOnSidewalks(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      count: 355,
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
          final bool isHorizontal =
              !rawType.contains('_v') &&
              !rawType.contains('_n') &&
              !rawType.contains('_s');

          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.trafficLight,
              worldWidth: 24,
              worldHeight: 155,
              isHorizontalRoad: isHorizontal,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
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
        } else if (rawType.startsWith('zone_')) {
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
              scenarioZones[rawType] = Rect.fromLTRB(minX, minY, maxX, maxY);
            }
          } else {
            scenarioZones[rawType] = Rect.fromLTWH(ox, oy, ow, oh);
          }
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

  // Bakes the ground texture for Mode 7 rendering
  Future _bakeWorldTexture() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (int r = 0; r < mapRows; r++) {
      for (int c = 0; c < mapCols; c++) {
        final double x = c * texTileSize;
        final double y = r * texTileSize;
        final bool alt = ((c + r) & 1) == 0;
        final TileType tile = worldGrid[r][c];
        switch (tile) {
          case TileType.grass:
            paint.color = alt
                ? const Color(0xFF32CD32)
                : const Color(0xFF2DAA2D);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            break;
          case TileType.sidewalk:
            paint.color = alt
                ? const Color(0xFFD8D8D8)
                : const Color(0xFFC8C8C8);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = const Color(0xFF9E9E9E);
            canvas.drawRect(Rect.fromLTWH(x, y, texTileSize, 2), paint);
            break;
          case TileType.asphalt:
          case TileType.intersection:
            paint.color = alt
                ? const Color(0xFF565656)
                : const Color(0xFF5C5C5C);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            break;
          case TileType.centerLineH:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = const Color(0xFFFFD54F);
            canvas.drawRect(
              Rect.fromLTWH(x, y + texTileSize * 0.46, texTileSize, 3.0),
              paint,
            );
            break;
          case TileType.centerLineV:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = const Color(0xFFFFD54F);
            canvas.drawRect(
              Rect.fromLTWH(x + texTileSize * 0.46, y, 3.0, texTileSize),
              paint,
            );
            break;
          case TileType.crosswalkH:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = Colors.white;
            canvas.drawRect(
              Rect.fromLTWH(x + 6, y + 2, 6, texTileSize - 4),
              paint,
            );
            canvas.drawRect(
              Rect.fromLTWH(x + 20, y + 2, 6, texTileSize - 4),
              paint,
            );
            break;
          case TileType.crosswalkV:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = Colors.white;
            canvas.drawRect(
              Rect.fromLTWH(x + 2, y + 6, texTileSize - 4, 6),
              paint,
            );
            canvas.drawRect(
              Rect.fromLTWH(x + 2, y + 20, texTileSize - 4, 6),
              paint,
            );
            break;
          case TileType.laneLineH:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = Colors.white;
            canvas.drawRect(
              Rect.fromLTWH(
                x + 4,
                y + texTileSize * 0.47,
                texTileSize - 8,
                2.5,
              ),
              paint,
            );
            break;
          case TileType.laneLineV:
            paint.color = const Color(0xFF585858);
            canvas.drawRect(
              Rect.fromLTWH(x, y, texTileSize, texTileSize),
              paint,
            );
            paint.color = Colors.white;
            canvas.drawRect(
              Rect.fromLTWH(
                x + texTileSize * 0.47,
                y + 4,
                2.5,
                texTileSize - 8,
              ),
              paint,
            );
            break;
        }
      }
    }
    final picture = recorder.endRecording();
    _worldTexture = await picture.toImage(
      (mapCols * texTileSize).toInt(),
      (mapRows * texTileSize).toInt(),
    );
  }

  // Bakes the top-right minimap (excluding trees, lights, and road signs)
  void _bakeMiniMap() {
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
    drawSky(canvas, width, height);
    drawTexturedMode7Ground(canvas, width, height);
    drawWorldObjects25D(canvas, width, height);
    playerCar.render(
      canvas,
      screenWidth: width,
      screenHeight: height,
      isOffRoad: isOffRoad,
    );
    drawHUD(canvas);
    scoringSystem.renderHUD(canvas, width);
    scenarioManager.renderTaskPanel(canvas, width);
    drawMiniMap(canvas, width);
  }

  void drawSky(Canvas canvas, double width, double height) {
    final skyPaint = Paint()..color = const Color(0xFF65B8FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height * horizon), skyPaint);
  }

  void drawTexturedMode7Ground(Canvas canvas, double width, double height) {
    if (_worldTexture == null) return;
    final double horizonY = height * horizon;
    final double groundHeight = height - horizonY;
    const double camFollowDist = 36.0;
    final double camX = playerCar.x - cos(playerCar.angle) * camFollowDist;
    final double camY = playerCar.y - sin(playerCar.angle) * camFollowDist;
    final double cosA = cos(playerCar.angle);
    final double sinA = sin(playerCar.angle);
    const double worldToTex = texTileSize / tileSize;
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
    final paint = Paint()
      ..shader = ImageShader(
        _worldTexture!,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
        filterQuality: FilterQuality.medium,
      );
    canvas.drawVertices(vertices, BlendMode.srcOver, paint);
  }

  void drawWorldObjects25D(Canvas canvas, double width, double height) {
    final double horizonY = height * horizon;
    const double camFollowDist = 36.0;
    final double camX = playerCar.x - cos(playerCar.angle) * camFollowDist;
    final double camY = playerCar.y - sin(playerCar.angle) * camFollowDist;
    final double cosA = cos(playerCar.angle);
    final double sinA = sin(playerCar.angle);
    final List<Map<String, dynamic>> renderList = [];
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
          renderList.add({
            'dist': forwardDist,
            'x': screenX,
            'y': screenY,
            'scale': scale,
            'type': 'prop',
            'data': prop,
          });
        }
      }
    }
    for (final npc in _npcManager.npcs) {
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
          renderList.add({
            'dist': forwardDist,
            'x': screenX,
            'y': screenY,
            'scale': scale,
            'type': 'npc',
            'data': npc,
          });
        }
      }
    }
    for (final car in _trafficManager.vehicles) {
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
          renderList.add({
            'dist': forwardDist,
            'x': screenX,
            'y': screenY,
            'scale': scale,
            'type': 'car',
            'data': car,
          });
        }
      }
    }

    renderList.sort(
      (a, b) => (b['dist'] as double).compareTo(a['dist'] as double),
    );
    for (final item in renderList) {
      final double x = item['x'];
      final double baseY = item['y'];
      final double scale = item['scale'];
      if (item['type'] == 'npc') {
        _npcManager.drawSingleNpc(
          canvas,
          npc: item['data'] as PedestrianNpc,
          x: x,
          baseY: baseY,
          scale: scale,
        );
      } else if (item['type'] == 'car') {
        _trafficManager.drawSingleVehicle(
          canvas,
          vehicle: item['data'] as NpcVehicle,
          x: x,
          baseY: baseY,
          scale: scale,
          playerAngle: playerCar.angle,
        );
      } else {
        final WorldProp prop = item['data'];
        if (prop.kind == PropKind.trafficLight) {
          final LightColor activeColor = TrafficLightSystem.getActiveSignal(
            _signalTimer,
            isHorizontalRoad: prop.isHorizontalRoad,
          );
          final bool facingPlayer = TrafficLightSystem.isPointingAtPlayer(
            lightX: prop.worldX,
            lightY: prop.worldY,
            facingAngle: prop.facingAngle,
            playerX: playerCar.x,
            playerY: playerCar.y,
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
          final ui.Image? sprite = _propSprites[prop.kind];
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

  void drawHUD(Canvas canvas) {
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
    const List<String> gearLabels = ['R', '1', '2', '3', '4', '5', '6'];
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
      gPainter.paint(
        canvas,
        Offset(gx + (21 - gPainter.width) / 2, gy + 2),
      );
    }

  }

  void drawMiniMap(Canvas canvas, double width) {
    final double left = width - miniMapSize - 24;
    const double top = 24;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left - 4, top - 4, miniMapSize + 8, miniMapSize + 8),
        const Radius.circular(10),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.7),
    );
    if (_miniMapPicture != null) {
      canvas.save();
      canvas.translate(left, top);
      canvas.drawPicture(_miniMapPicture!);
      canvas.restore();
    }
    final double px = left + (playerCar.x / (mapCols * tileSize)) * miniMapSize;
    final double py = top + (playerCar.y / (mapRows * tileSize)) * miniMapSize;
    canvas.drawCircle(Offset(px, py), 4.0, Paint()..color = Colors.redAccent);
    canvas.drawLine(
      Offset(px, py),
      Offset(px + cos(playerCar.angle) * 10, py + sin(playerCar.angle) * 10),
      Paint()
        ..color = Colors.yellowAccent
        ..strokeWidth = 2,
    );
  }
}
