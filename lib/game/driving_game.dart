import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../structures/buildings.dart';
import '../structures/houses.dart';
import '../structures/shops.dart';
import '../coponents/car.dart';
import '../coponents/npc.dart';
import '../coponents/traffic_light.dart';

//this inherits functionalities inside FlameGame (e.g. Updating the game,Rendering Objects, managing components, handling the game lifecycle)
class Pseudo3DTiledSimulator extends FlameGame
    with HasKeyboardHandlerComponents {
  //with HasKeyboardHandlerComponents is a mixin that allows a class to acquire additional functionability without inheriting from other class.
  // It enables keyboard-handler support for game components. Basically it tell it to listn for keyboard presses.
  @override
  Future<void> onLoad() async {
    //onload is a lifecycle method called it runs once and adds the actual world into the game.
    add(LTODrivingSim());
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
  trafficLight,
  house,
  shop,
  apartment,
  hospital,
  school,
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

  WorldProp({
    required this.worldX,
    required this.worldY,
    required this.kind,
    required this.worldWidth,
    required this.worldHeight,
    this.isHorizontalRoad = true,
    this.facingAngle = 0.0,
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
    await _loadStructureSprites(); //loads the images for the structures
    await _npcManager.bakeWalkingSprites(); //prepares pedestrian graphics
    await loadTiledMap(); //read the tiled map and converts its information into the game's internal grid
    await _bakeWorldTexture(); //creates the ground texture used by the psuedo-3d rendering system
    _bakeMiniMap(); //creates minimap image.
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
    // autmatically places traffic lights, and if no custom buildings were found, it will automatically generates structures
    final bool hasCustomBuildings = _loadPropsFromTiledObjects(mapElement);
    // _autoPlaceTrafficLightsAtCrosswalks();
    if (!hasCustomBuildings) {
      _autoPopulateBuildingsAndTrees();
    }

    // Tells NPCManager from npc.dart to spawn 35 pedestriands using the sidewalk info
    _npcManager.spawnOnSidewalks(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      count: 35,
    );

    // Tells the playerCar from car.dart to spawn the car on the road
    playerCar.spawnOnRoad(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
    );
  }

  // This function checks the object layer of tiled map.
  // It loops through objects and examines their type or class
  // If an object has house, it creates or adds a WorldProp representing a house
  // with the same applies to shops, hospitaks, schools, apartments, trees, and traffic lights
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
              worldWidth: 350,
              worldHeight: 350,
            ),
          );
        } else if (rawType.contains('school')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.school,
              worldWidth: 370,
              worldHeight: 260,
            ),
          );
        } else if (rawType.contains('hotel')) {
          foundBuildings = true;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.hotel,
              worldWidth: 290,
              worldHeight: 440,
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
              worldWidth: 280,
              worldHeight: 410,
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

          // Read rotation attribute from Tiled (in degrees) or fallback to name suffix
          final double tiledRotDeg =
              double.tryParse(obj.getAttribute('rotation') ?? '0') ?? 0.0;

          double facing = tiledRotDeg * pi / 180.0;
          if (tiledRotDeg == 0.0) {
            if (rawType.endsWith('_n')) facing = -pi / 2; // Faces North (up)
            if (rawType.endsWith('_s')) facing = pi / 2; // Faces South (down)
            if (rawType.endsWith('_w')) facing = pi; // Faces West (left)
            if (rawType.endsWith('_e')) facing = 0.0; // Faces East (right)
          }

          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.trafficLight,
              worldWidth: 24,
              worldHeight: 155,
              isHorizontalRoad: isHorizontal,
              facingAngle: facing,
            ),
          );
        }
      }
    }
    return foundBuildings;
  }

  // This name of this function explains what it does
  // It automatically generates buildings and trees (will fix soon)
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
        final int roll = rand.nextInt(12);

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
              worldWidth: 350,
              worldHeight: 350,
            ),
          );
        } else if (roll == 6) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.school,
              worldWidth: 370,
              worldHeight: 260,
            ),
          );
        } else if (roll == 7) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.hotel,
              worldWidth: 290,
              worldHeight: 440,
            ),
          );
        } else if (roll == 8) {
          worldProps.add(
            WorldProp(
              worldX: wx,
              worldY: wy,
              kind: PropKind.apartment,
              worldWidth: 280,
              worldHeight: 410,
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

  // This function scans the Map for sidewalk tiles near crosswalks (will fix soon)
  // It inspects the grid and places traffic light poles at sidewalk corners next to crosswalks
  // void _autoPlaceTrafficLightsAtCrosswalks() {
  //   for (int r = 1; r < mapRows - 1; r++) {
  //     for (int c = 1; c < mapCols - 1; c++) {
  //       if (worldGrid[r][c] != TileType.sidewalk) continue;
  //       if ((worldGrid[r + 1][c] == TileType.crosswalkH &&
  //               worldGrid[r][c - 1] != TileType.crosswalkH) ||
  //           (worldGrid[r - 1][c] == TileType.crosswalkH &&
  //               worldGrid[r][c + 1] != TileType.crosswalkH)) {
  //         worldProps.add(
  //           WorldProp(
  //             worldX: c * tileSize + tileSize * 0.5,
  //             worldY: r * tileSize + tileSize * 0.5,
  //             kind: PropKind.trafficLight,
  //             worldWidth: 24,
  //             worldHeight: 155,
  //             isHorizontalRoad: true,
  //           ),
  //         );
  //       } else if ((worldGrid[r][c + 1] == TileType.crosswalkV &&
  //               worldGrid[r - 1][c] != TileType.crosswalkV) ||
  //           (worldGrid[r][c - 1] == TileType.crosswalkV &&
  //               worldGrid[r + 1][c] != TileType.crosswalkV)) {
  //         worldProps.add(
  //           WorldProp(
  //             worldX: c * tileSize + tileSize * 0.5,
  //             worldY: r * tileSize + tileSize * 0.5,
  //             kind: PropKind.trafficLight,
  //             worldWidth: 24,
  //             worldHeight: 155,
  //             isHorizontalRoad: false,
  //           ),
  //         );
  //       }
  //     }
  //   }
  // }

  // this switch statement checks the value of gid and returns the corresponding tile type (will fix later).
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

  // This section of the code is important for pseudo-3d since this will create the illusion. (explained at README)
  // _bakeWorldTexture() loops through worldGrid, draws every green grass tile, gray asphalt road, yellow center line,
  // and white crosswalk stripe onto that giant sticker, and saves it as one single image (_worldTexture).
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

  // This functions also does the exact same thing at a tiny scale
  // It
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
      if (prop.kind != PropKind.trafficLight && prop.kind != PropKind.tree) {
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

  // this Section handles and detects which keys are currently pressed.
  // onKeyEvent: Forwards any pressed keyboard keys straight to playerCar.handleKeyEvent(...)
  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    return playerCar.handleKeyEvent(keysPressed.cast<LogicalKeyboardKey>());
  }

  // getTileAtWorld(wx, wy) converts pixel coordinates (like x = 640) into grid coordinates (col = 10) by dividing by tileSize (64.0).
  // In other words, it Identifies the tile under the player
  TileType getTileAtWorld(double wx, double wy) {
    final int col = (wx / tileSize).floor();
    final int row = (wy / tileSize).floor();
    if (row < 0 || row >= mapRows || col < 0 || col >= mapCols) {
      return TileType.grass;
    }
    return worldGrid[row][col];
  }

  // Checks if the tile directly under your car is grass or sidewalk (a Getter).
  bool get isOffRoad {
    final tile = getTileAtWorld(playerCar.x, playerCar.y);
    return tile == TileType.grass || tile == TileType.sidewalk;
  }

  // dt (delta time) it represents the amount of time (in seconds) that has passed since the previous update.
  // It advances the traffic light timer (_signalTimer), tells _npcManager to move pedestrians, and tells playerCar to move.
  @override
  void update(double dt) {
    super.update(dt);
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
  }

  //======================================================================================================================
  //======================================================================================================================
  //======================================================================================================================
  // This section of the code draws everything (Made with AI)

  // The first function is the main rendering function that is responsible for drawing the game on the screen.
  // Flame Repeatedly calls this function to draw the curretn state of the game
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
    drawMiniMap(canvas, width);
  }

  // draws the sky
  void drawSky(Canvas canvas, double width, double height) {
    final skyPaint = Paint()..color = const Color(0xFF65B8FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height * horizon), skyPaint);
  }

  // The main function that creates the Psuedo-3D perspective road illusion
  // How it works:
  // 1. It slices the bottom half of the screen into 160 horizontal strips from the horizon down to the bottom edge.
  // 2. Strips near the horizon represent ground far away (zoomed out, showing a wide slice of the map).
  // 3. Strips near the bottom represent ground close to your bumper (zoomed in, showing a narrow slice of the map).
  // 4. canvas.drawVertices(...) stretches the appropriate piece of _worldTexture across each strip using your GPU, creating a fast 3D floor.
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

  // This function places flat 2D images (buildings, trees, traffic lights, pedestrians)
  // onto the 3D ground so they shrink in the distance and grow as you drive closer.
  // How it works:
  // 1. Relative Position (forwardDist & lateralDist): Uses trigonometry (cos and sin) to calculate how far ahead of the car and how far left/right of the car each object is. Objects behind the camera (forwardDist <= 20) are ignored.
  // 2. Perspective Scaling: Calculates scale = focalLength / forwardDist. As forwardDist gets smaller (closer to you), scale gets larger.
  // 3. Painter's Algorithm (renderList.sort): Sorts all visible objects from farthest to closest. Drawing distant buildings first and close buildings last ensures close objects properly overlap objects behind them.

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
      } else {
        final WorldProp prop = item['data'];
        if (prop.kind == PropKind.trafficLight) {
          final LightColor activeColor = TrafficLightSystem.getActiveSignal(
            _signalTimer, // (Use your class's signal timer variable name if different)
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

  // drawHUD: Draws the dark translucent box in the top-left corner displaying your formatted speed (000)
  // and gear (D, R, or N). Speed turns orange if isOffRoad is true.
  void drawHUD(Canvas canvas) {
    final bgRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, 24, 175, 76),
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
    speedPainter.paint(canvas, const Offset(38, 34));
    final gearPainter = TextPainter(
      text: TextSpan(
        text: '${playerCar.currentGear} • KM/H',
        style: const TextStyle(
          color: Colors.greenAccent,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    gearPainter.paint(canvas, const Offset(115, 46));
  }

  // drawMiniMap: Stamps the pre-baked _miniMapPicture in the top-right corner,
  // then draws a live red dot for your car and a yellow line showing which direction you are facing.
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
