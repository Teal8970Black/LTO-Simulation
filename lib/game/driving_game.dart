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
import '../structures/traffic_signs.dart';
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
  roadSign,

  // stuctures
  house,
  shop,
  apartment,
  hospital,
  school,
  schoolSmall,
  hotel,
  building,
  tree,
}

class TiledTileSprite {
  final ui.Image image;
  final Rect sourceRect;

  const TiledTileSprite({required this.image, required this.sourceRect});
}

//This is a container holding the exact world X & Y coordinates, size, and type of a signle building, tree or traffic light.
//later to be called when placing structures. (reusable)
class WorldProp {
  final double worldX; //Horizontal Posiiton of an object
  final double worldY; //Vertical Posiiton of an object
  final PropKind kind; //Type of Object
  final BuildingKind? buildingKind;
  final double worldWidth; //Object's world width
  final double worldHeight; //Object's world height
  final String?
  signName; //Used by roadSign (e.g., "sign_stop", "sign_school_zone")
  final bool hasCollision; //Used by roadSign (true = has collision box, false = no collision box)
  final double collisionWidth;
  final double collisionDepth;
  final bool isHorizontalRoad;
  final double facingAngle; // Direction the signal bulbs face (in radians)
  final int speedLimit; // Used by speedLimitSign (e.g., 30, 40, 60)
  final bool
  oneWayRight; // Used by oneWaySign (true = right arrow, false = left arrow)
  int? tiledGid;

  Rect get collisionRect => Rect.fromCenter(
    center: Offset(worldX, worldY),
    width: collisionWidth,
    height: collisionDepth,
  );

  WorldProp({
    required this.worldX,
    required this.worldY,
    required this.kind,
    this.buildingKind,
    required this.worldWidth,
    required this.worldHeight,
    this.signName,
    this.hasCollision = true,
    this.collisionWidth = 36.0,
    this.collisionDepth = 36.0,
    this.isHorizontalRoad = true,
    this.facingAngle = 0.0,
    this.speedLimit = 40,
    this.oneWayRight = true,
    this.tiledGid,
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
  static const double texTileSize = 16.0;
  static const Map<int, String> _signTileIdToName = {
    112: 'sign_barrier_h',
    113: 'sign_barrier_v',
    114: 'sign_barricade',
    115: 'sign_roundabout_island',
    116: 'sign_cone',
    117: 'sign_fire_hydrant',
    118: 'traffic_light_s',
    119: 'traffic_light_s',
    120: 'ped_walk',
    121: 'ped_stop',
    122: 'sign_stud',
    123: 'sign_marker_star',
    124: 'sign_flag',
    125: 'sign_chevron',
    126: 'sign_stop',
    127: 'sign_give_way',
    128: 'sign_no_entry',
    129: 'sign_no_cars',
    130: 'sign_no_motorcycles',
    131: 'sign_no_trucks',
    132: 'sign_no_bicycles',
    133: 'sign_no_handcarts',
    134: 'sign_no_left_turn',
    135: 'sign_no_right_turn',
    136: 'sign_no_u_turn',
    137: 'sign_no_parking',
    138: 'sign_no_passing',
    139: 'sign_no_overtaking',
    140: 'sign_no_horn',
    141: 'sign_speed_30',
    142: 'sign_speed_40',
    143: 'sign_speed_50',
    144: 'sign_speed_60',
    145: 'sign_speed_100',
    146: 'sign_min_speed_40',
    147: 'sign_end_speed_60',
    148: 'sign_width_2m',
    149: 'sign_height_3_5m',
    150: 'sign_checkpoint',
    151: 'sign_go_straight',
    152: 'sign_turn_left',
    153: 'sign_keep_right',
    154: 'sign_pass_either_side',
    155: 'sign_turn_right_ahead',
    156: 'sign_two_way_ahead',
    157: 'sign_roundabout_mandatory',
    158: 'sign_one_way_right',
    159: 'sign_one_way_straight',
    160: 'sign_stop_here',
    161: 'sign_no_stopping',
    162: 'sign_no_parking_blue',
    163: 'sign_no_loading',
    164: 'sign_no_waiting',
    165: 'sign_loading_zone',
    166: 'sign_loading_unloading',
    167: 'sign_2h_parking',
    168: 'sign_1h_parking',
    169: 'sign_bus_stop',
    170: 'sign_tow_away',
    171: 'sign_parking_area',
    172: 'sign_no_pedestrians',
    173: 'sign_priority_road',
    174: 'sign_sharp_curve_junction',
    175: 'sign_winding_road_s',
    176: 'sign_sharp_turn',
    177: 'sign_winding_road_w',
    178: 'sign_slippery_road',
    179: 'sign_side_road',
    180: 'sign_t_junction',
    181: 'sign_y_junction',
    182: 'sign_crossroads',
    183: 'sign_staggered_road',
    184: 'sign_merging_traffic',
    185: 'sign_roundabout_warning',
    186: 'sign_traffic_lights_ahead',
    187: 'sign_steep_descent',
    188: 'sign_give_way_ahead',
    189: 'sign_road_narrows',
    190: 'sign_narrow_bridge',
    191: 'sign_two_way_traffic',
    192: 'sign_uneven_road',
    193: 'sign_falling_rocks',
    194: 'sign_ped_crossing_warn',
    195: 'sign_children_warn',
    196: 'sign_steep_grade',
    197: 'sign_loose_gravel',
    198: 'sign_road_work',
    199: 'sign_detour',
    200: 'sign_railroad_x',
    201: 'sign_level_crossing',
    202: 'sign_obstacle',
    203: 'sign_crosswind',
    204: 'sign_ped_crossing_hv',
    205: 'sign_school_zone',
    206: 'sign_pwd_crossing',
    207: 'sign_bicycle_crossing',
    208: 'sign_town_dir',
    209: 'sign_city_dir',
    210: 'sign_exit',
    211: 'sign_arrow_dir',
    212: 'sign_tourist_area',
    213: 'sign_route_5',
    214: 'sign_ah26',
    215: 'sign_km_post',
    216: 'sign_end_route',
    217: 'sign_expressway_x',
    218: 'sign_hospital',
    219: 'sign_first_aid',
    220: 'sign_telephone',
    221: 'sign_gas_station',
    222: 'sign_parking_svc',
    223: 'sign_service_zone',
    224: 'sign_rest_area',
    225: 'sign_info',
    226: 'sign_ferry',
    227: 'sign_refreshments',
    228: 'sign_airport',
    229: 'sign_wc',
  };

  static const Map<int, String> _structureTileIdToName = {
    0: 'building_hospital',
    1: 'building_hotel',
    2: 'building_school',
    3: 'tree_1',
    4: 'tree_2',
    5: 'tree_3',
    6: 'tree_4',
  };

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
  Map<BuildingKind, BuildingSprite> _buildingSprites = {};

  final GameRenderer _renderer = GameRenderer(); // imported from rendering.dart
  final PlayerCar playerCar = PlayerCar(); // imported from the car.dart
  final NpcManager _npcManager = NpcManager(); //imported from the npc.dart
  final NpcTrafficManager _trafficManager = NpcTrafficManager();
  final ScoringSystem scoringSystem = ScoringSystem();
  final ScenarioManager scenarioManager = ScenarioManager();
  final Map<String, Rect> scenarioZones = {};
  final List<RoadMarkingZone> roadZones = [];
  Map<String, List<int>> _tiledLayers = {};
  Map<int, TiledTileSprite> _tiledTileSprites = {};

  double _signalTimer = 0.0; //tracks the elapse time for the traffic light

  //This runs setup steps in order when LTODrivingSim is loaded
  @override
  Future<void> onLoad() async {
    await playerCar.bakeCarSprite(); //prepares the player's car sprite
    await SignSpriteSheet.load(); //prepares the traffic sign sprite sheet
    _buildingSprites = await loadAllBuildings();
    await _loadStructureSprites(); //loads the images for the structures
    await _npcManager.bakeWalkingSprites(); //prepares pedestrian graphics
    await _trafficManager.bakeVehicleSprites(); //prepares AI vehicle sprites
    await loadTiledMap(); //read the tiled map and converts its information into the game's internal grid
    await _renderer.bakeWorldTexture(
      mapRows: mapRows,
      mapCols: mapCols,
      texTileSize: texTileSize,
      tileLayers: _tiledLayers,
      tileSprites: _tiledTileSprites,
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
      worldProps: worldProps,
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
    worldProps.clear();
    scenarioZones.clear();
    roadZones.clear();
    if (_buildingSprites.isEmpty) {
      _buildingSprites = await loadAllBuildings();
    }
    final String tmxString = await rootBundle.loadString(
      'assets/tiles/map240_pseudo.tmx',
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

    // Collect all tileset firstgids in descending order so GIDs can be
    // converted to their local tile IDs.
    final List<int> firstGids =
        mapElement
            .findElements('tileset')
            .map((ts) => int.tryParse(ts.getAttribute('firstgid') ?? '1') ?? 1)
            .toList()
          ..sort((a, b) => b.compareTo(a));

    final Map<String, List<int>> layers = {
      for (final layer in mapElement.findElements('layer'))
        layer.getAttribute('name') ?? '': _readTiledLayerGids(layer),
    };
    _tiledLayers = layers;
    final Map<int, String> tileObjectNames = await _loadTiledObjectNames(
      mapElement,
    );
    final Map<String, int> signTileGids = {
      for (final entry in tileObjectNames.entries)
        if (entry.value.startsWith('sign_')) entry.value: entry.key,
    };
    final Set<int> usedTileGids = {
      for (final gids in layers.values)
        for (final gid in gids)
          if ((gid & 0x1FFFFFFF) != 0) gid & 0x1FFFFFFF,
    };
    for (final group in mapElement.findElements('objectgroup')) {
      for (final object in group.findElements('object')) {
        final int? gid = int.tryParse(object.getAttribute('gid') ?? '');
        if (gid != null && (gid & 0x1FFFFFFF) != 0) {
          usedTileGids.add(gid & 0x1FFFFFFF);
        }
        final String objectType =
            (object.getAttribute('type') ??
                    object.getAttribute('name') ??
                    '')
                .toLowerCase();
        final int? signGid = signTileGids[objectType];
        if (signGid != null) usedTileGids.add(signGid);
      }
    }
    _tiledTileSprites = await _loadTiledTileSprites(mapElement, usedTileGids);
    final List<int> groundGids = _requiredLayer(layers, 'ground');
    final List<int> roadGids = _requiredLayer(layers, 'road');
    final List<int> markingGids = _requiredLayer(layers, 'marks');

    for (int i = 0; i < mapRows * mapCols; i++) {
      TileType type = _mapGroundTileGidToType(
        _localTileId(groundGids[i], firstGids),
      );

      final int roadGid = roadGids[i];
      if ((roadGid & 0x1FFFFFFF) != 0) {
        type = _mapRoadTileGidToType(_localTileId(roadGid, firstGids));
      }

      final int markingGid = markingGids[i];
      final TileType? marking = _mapMarkingTileGidToType(
        _localTileId(markingGid, firstGids),
      );
      if (marking != null) {
        type = (markingGid & 0x20000000) != 0
            ? _transposeTileType(marking)
            : marking;
      }

      worldGrid[i ~/ mapCols][i % mapCols] = type;
    }

    final double worldScale =
        tileSize / double.parse(mapElement.getAttribute('tilewidth')!);
    _loadPropsFromTiledObjects(
      mapElement,
      tileObjectNames: tileObjectNames,
      signTileGids: signTileGids,
      worldScale: worldScale,
    );
    // Tells NPCManager from npc.dart to spawn pedestrians using the sidewalk info
    _npcManager.spawnOnSidewalks(
      worldGrid: worldGrid,
      mapRows: mapRows,
      mapCols: mapCols,
      tileSize: tileSize,
      count: 45,
      worldProps: worldProps,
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
      worldProps: worldProps,
      count: 50,
      roadZones: roadZones,
    );
  }

  List<int> _readTiledLayerGids(XmlElement layer) {
    final Iterable<XmlElement> dataElements = layer.findElements('data');
    if (dataElements.isEmpty ||
        dataElements.first.getAttribute('encoding') != 'csv') {
      throw FormatException(
        'Expected CSV tile data in Tiled layer "${layer.getAttribute('name')}".',
      );
    }

    final List<int> gids = dataElements.first.innerText
        .split(',')
        .map((value) => int.parse(value.trim()))
        .toList();
    if (gids.length != mapRows * mapCols) {
      throw FormatException(
        'Tiled layer "${layer.getAttribute('name')}" has '
        '${gids.length} cells; expected ${mapRows * mapCols}.',
      );
    }
    return gids;
  }

  List<int> _requiredLayer(Map<String, List<int>> layers, String name) {
    final List<int>? gids = layers[name];
    if (gids == null) {
      throw FormatException('Required Tiled layer "$name" is missing.');
    }
    return gids;
  }

  Future<Map<int, TiledTileSprite>> _loadTiledTileSprites(
    XmlElement mapElement,
    Set<int> usedTileGids,
  ) async {
    final Map<String, ui.Image> images = {};
    final Map<int, TiledTileSprite> tileSprites = {};

    Future<ui.Image> loadImage(String assetPath) async {
      final String normalizedPath = assetPath.replaceAll('\\', '/');
      final ui.Image? cachedImage = images[normalizedPath];
      if (cachedImage != null) return cachedImage;

      final imageData = await rootBundle.load(normalizedPath);
      final ui.Codec codec = await ui.instantiateImageCodec(
        imageData.buffer.asUint8List(
          imageData.offsetInBytes,
          imageData.lengthInBytes,
        ),
      );
      final ui.Image image = (await codec.getNextFrame()).image;
      images[normalizedPath] = image;
      return image;
    }

    for (final XmlElement mapTileset in mapElement.findElements('tileset')) {
      final int firstGid =
          int.tryParse(mapTileset.getAttribute('firstgid') ?? '') ?? 0;
      final String? tilesetSource = mapTileset.getAttribute('source');
      final XmlElement tilesetData;
      if (tilesetSource == null) {
        tilesetData = mapTileset;
      } else {
        final String normalizedSource = tilesetSource.replaceAll('\\', '/');
        final XmlDocument tilesetDocument = XmlDocument.parse(
          await rootBundle.loadString('assets/tiles/$normalizedSource'),
        );
        tilesetData = tilesetDocument.rootElement;
      }

      final List<XmlElement> atlasImages = tilesetData
          .findElements('image')
          .toList();
      if (atlasImages.isNotEmpty) {
        final int columns =
            int.tryParse(tilesetData.getAttribute('columns') ?? '') ?? 0;
        final int tileCount =
            int.tryParse(tilesetData.getAttribute('tilecount') ?? '') ?? 0;
        if (columns <= 0 || tileCount <= 0) continue;

        final String imageSource =
            atlasImages.first.getAttribute('source') ?? '';
        if (imageSource.isEmpty) continue;
        final String tilesetDirectory =
            tilesetSource != null && tilesetSource.contains('/')
            ? tilesetSource.substring(0, tilesetSource.lastIndexOf('/') + 1)
            : '';
        final ui.Image image = await loadImage(
          'assets/tiles/$tilesetDirectory$imageSource',
        );
        final int tileWidth =
            int.tryParse(tilesetData.getAttribute('tilewidth') ?? '') ?? 0;
        final int tileHeight =
            int.tryParse(tilesetData.getAttribute('tileheight') ?? '') ?? 0;
        final int margin =
            int.tryParse(tilesetData.getAttribute('margin') ?? '') ?? 0;
        final int spacing =
            int.tryParse(tilesetData.getAttribute('spacing') ?? '') ?? 0;

        for (int tileId = 0; tileId < tileCount; tileId++) {
          final int gid = firstGid + tileId;
          if (!usedTileGids.contains(gid)) continue;
          final int sourceX =
              margin + (tileId % columns) * (tileWidth + spacing);
          final int sourceY =
              margin + (tileId ~/ columns) * (tileHeight + spacing);
          tileSprites[gid] = TiledTileSprite(
            image: image,
            sourceRect: Rect.fromLTWH(
              sourceX.toDouble(),
              sourceY.toDouble(),
              tileWidth.toDouble(),
              tileHeight.toDouble(),
            ),
          );
        }
        continue;
      }

      for (final XmlElement tile in tilesetData.findElements('tile')) {
        final int? tileId = int.tryParse(tile.getAttribute('id') ?? '');
        if (tileId == null) continue;
        final int gid = firstGid + tileId;
        if (!usedTileGids.contains(gid)) continue;
        final List<XmlElement> tileImages = tile.findElements('image').toList();
        if (tileImages.isEmpty) continue;

        final String imageSource =
            tileImages.first.getAttribute('source') ?? '';
        if (imageSource.isEmpty) continue;
        final String tilesetDirectory =
            tilesetSource != null && tilesetSource.contains('/')
            ? tilesetSource.substring(0, tilesetSource.lastIndexOf('/') + 1)
            : '';
        final ui.Image image = await loadImage(
          'assets/tiles/$tilesetDirectory$imageSource',
        );
        tileSprites[gid] = TiledTileSprite(
          image: image,
          sourceRect: Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
        );
      }
    }

    return tileSprites;
  }

  int _localTileId(int gid, List<int> firstGids) {
    final int rawGid = gid & 0x1FFFFFFF;
    if (rawGid == 0) return 0;
    for (final int firstGid in firstGids) {
      if (rawGid >= firstGid) return rawGid - firstGid + 1;
    }
    return 0;
  }

  Future<Map<int, String>> _loadTiledObjectNames(XmlElement mapElement) async {
    final Map<int, String> objectNames = {};
    for (final XmlElement tileset in mapElement.findElements('tileset')) {
      final String? source = tileset.getAttribute('source');
      if (source == null) continue;

      final int firstGid = int.parse(tileset.getAttribute('firstgid')!);
      final XmlDocument tilesetDocument = XmlDocument.parse(
        await rootBundle.loadString('assets/tiles/$source'),
      );
      for (final XmlElement tile in tilesetDocument.findAllElements('tile')) {
        String? name = tile.getAttribute('type');
        for (final XmlElement property
            in tile
                .findElements('properties')
                .expand((properties) => properties.findElements('property'))) {
          if (property.getAttribute('name') == 'name') {
            name ??= property.getAttribute('value');
            break;
          }
        }
        if (name != null) {
          objectNames[firstGid + int.parse(tile.getAttribute('id')!)] = name
              .toLowerCase();
        }
      }
    }
    return objectNames;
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
  void _loadPropsFromTiledObjects(
    XmlElement mapElement, {
    required Map<int, String> tileObjectNames,
    required Map<String, int> signTileGids,
    required double worldScale,
  }) {
    int signsFirstGid = 0;
    int structuresFirstGid = 0;
    for (final XmlElement tileset in mapElement.findElements('tileset')) {
      final String? source = tileset.getAttribute('source');
      final int firstGid =
          int.tryParse(tileset.getAttribute('firstgid') ?? '') ?? 0;
      if (source?.endsWith('lto_signs_palette.tsx') ?? false) {
        signsFirstGid = firstGid;
      } else if (source?.endsWith('lto_structures_palette.tsx') ?? false) {
        structuresFirstGid = firstGid;
      }
    }

    for (final group in mapElement.findElements('objectgroup')) {
      for (final obj in group.findElements('object')) {
        final int propCountBefore = worldProps.length;
        final Map<String, String> objectProperties = {};
        for (final XmlElement properties in obj.findElements('properties')) {
          for (final XmlElement property in properties.findElements(
            'property',
          )) {
            final String? name = property.getAttribute('name');
            if (name != null) {
              objectProperties[name] =
                  property.getAttribute('value') ?? property.innerText;
            }
          }
        }
        final double? collisionWidthPx = double.tryParse(
          objectProperties['collision_width_px'] ?? '',
        );
        final double? collisionDepthPx = double.tryParse(
          objectProperties['collision_depth_px'] ?? '',
        );
        final int? objectGid = int.tryParse(obj.getAttribute('gid') ?? '');
        final int? rawObjectGid = objectGid == null
            ? null
            : objectGid & 0x1FFFFFFF;
        final String? tileObjectType = rawObjectGid == null
            ? null
            : tileObjectNames[rawObjectGid];
        final String objectType = (obj.getAttribute('type') ?? '').trim();
        final String objectName = (obj.getAttribute('name') ?? '').trim();
        final bool hasNamedObject = objectName.isNotEmpty &&
            objectName.toLowerCase() != 'object';
        String rawType =
            (objectType.isNotEmpty
                    ? objectType
                    : hasNamedObject
                    ? objectName
                    : tileObjectType ?? '')
                .toLowerCase();
        if (tileObjectType != null &&
            tileObjectType.startsWith('sign_') &&
            (!rawType.startsWith('sign_') ||
                !signTileGids.containsKey(rawType))) {
          rawType = tileObjectType;
        }
        if (rawType.isEmpty && rawObjectGid != null) {
          if (structuresFirstGid > 0 && rawObjectGid >= structuresFirstGid) {
            rawType =
                _structureTileIdToName[rawObjectGid - structuresFirstGid] ?? '';
          } else if (signsFirstGid > 0 && rawObjectGid >= signsFirstGid) {
            rawType = _signTileIdToName[rawObjectGid - signsFirstGid] ?? '';
          }
        }
        final int? signTileGid = rawType.startsWith('sign_')
            ? signTileGids[rawType]
            : null;
        if (rawType.startsWith('sign_') && signTileGid == null) {
          throw FormatException(
            'No matching sign tile in lto_signs_palette.tsx for "$rawType".',
          );
        }
        final int? propTileGid = signTileGid ?? rawObjectGid;
        final double ox =
            (double.tryParse(obj.getAttribute('x') ?? '0') ?? 0) * worldScale;
        final double oy =
            (double.tryParse(obj.getAttribute('y') ?? '0') ?? 0) * worldScale;
        final double ow =
            (double.tryParse(obj.getAttribute('width') ?? '0') ?? 0) *
            worldScale;
        final double oh =
            (double.tryParse(obj.getAttribute('height') ?? '0') ?? 0) *
            worldScale;
        final bool isTileObject = obj.getAttribute('gid') != null;
        final double centerX = ox + ow * 0.5;
        final double centerY = isTileObject ? oy - oh * 0.5 : oy + oh * 0.5;
        final BuildingKind? bKind = buildingKindFromName(rawType);
        if (rawType.startsWith('sign_') ||
            rawType == 'ped_walk' ||
            rawType == 'ped_stop') {
          final String baseSignName = rawType.replaceFirst(
            RegExp(r'_[nsew]$'),
            '',
          );
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.roadSign,
              worldWidth: ow > 0 ? ow : 16,
              worldHeight: oh > 0 ? oh : 16,
              signName: baseSignName,
              tiledGid: propTileGid,
              hasCollision: true,
              collisionWidth: baseSignName == 'sign_cone' ||
                      baseSignName == 'sign_fire_hydrant'
                  ? (collisionWidthPx != null
                        ? collisionWidthPx * worldScale
                        : 16)
                  : 8,
              collisionDepth: baseSignName == 'sign_cone' ||
                      baseSignName == 'sign_fire_hydrant'
                  ? (collisionDepthPx != null
                        ? collisionDepthPx * worldScale
                        : 16)
                  : 8,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (bKind != null) {
          final BuildingSpec spec = kBuildingSpecs[bKind]!;
          final BuildingSprite sprite = _buildingSprites[bKind]!;
          final double visualW = ow > 0 ? ow : spec.widthTiles * tileSize;
          final double visualH = oh > 0 ? oh : visualW * sprite.aspect;
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: switch (bKind) {
                BuildingKind.hospital => PropKind.hospital,
                BuildingKind.hotel => PropKind.hotel,
                BuildingKind.school => PropKind.school,
                _ => PropKind.building,
              },
              buildingKind: bKind,
              worldWidth: visualW,
              worldHeight: visualH,
              collisionWidth: ow > 0 ? ow : spec.collisionWidth,
              collisionDepth: oh > 0 ? oh : spec.collisionDepth,
            ),
          );
        } else if (rawType.contains('house')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.house,
              worldWidth: ow > 0 ? ow : 260,
              worldHeight: oh > 0 ? oh : 220,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('shop') || rawType.contains('store')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.shop,
              worldWidth: ow > 0 ? ow : 300,
              worldHeight: oh > 0 ? oh : 210,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('hospital')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.hospital,
              worldWidth: ow > 0 ? ow : 580,
              worldHeight: oh > 0 ? oh : 340,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('school_small') ||
            rawType.contains('small_school')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.schoolSmall,
              worldWidth: ow > 0 ? ow : 280,
              worldHeight: oh > 0 ? oh : 210,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('big_school')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.school,
              worldWidth: ow > 0 ? ow : 340,
              worldHeight: oh > 0 ? oh : 390,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('hotel')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.hotel,
              worldWidth: ow > 0 ? ow : 360,
              worldHeight: oh > 0 ? oh : 520,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('apartment') ||
            rawType.contains('building')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.apartment,
              worldWidth: ow > 0 ? ow : 320,
              worldHeight: oh > 0 ? oh : 380,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
            ),
          );
        } else if (rawType.contains('tree') || rawType.contains('bush')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.tree,
              worldWidth: ow > 0 ? ow : 140,
              worldHeight: oh > 0 ? oh : 180,
              tiledGid: propTileGid,
              collisionWidth: collisionWidthPx != null
                  ? collisionWidthPx * worldScale
                  : ow > 0
                  ? ow
                  : 36,
              collisionDepth: collisionDepthPx != null
                  ? collisionDepthPx * worldScale
                  : oh > 0
                  ? oh
                  : 36,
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
              worldWidth: ow > 0 ? ow : 24,
              worldHeight: oh > 0 ? oh : 155,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
              worldWidth: ow > 0 ? ow : 44,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
              worldWidth: ow > 0 ? ow : 42,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
              worldWidth: ow > 0 ? ow : 52,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
              worldWidth: ow > 0 ? ow : 42,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
              facingAngle: _parseTiledFacingAngle(obj, rawType),
            ),
          );
        } else if (rawType.startsWith('school_zone')) {
          worldProps.add(
            WorldProp(
              worldX: centerX,
              worldY: centerY,
              kind: PropKind.schoolZoneSign,
              worldWidth: ow > 0 ? ow : 46,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
              worldWidth: ow > 0 ? ow : 46,
              worldHeight: oh > 0 ? oh : 135,
              collisionWidth: ow > 0 ? ow : 36,
              collisionDepth: oh > 0 ? oh : 36,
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
                final double px =
                    ox + (double.tryParse(coords[0]) ?? 0) * worldScale;
                final double py =
                    oy + (double.tryParse(coords[1]) ?? 0) * worldScale;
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
        if (propTileGid != null && worldProps.length > propCountBefore) {
          worldProps.last.tiledGid = propTileGid;
        }
      }
    }
  }

  TileType _mapGroundTileGidToType(int localId) {
    return localId == 5 ? TileType.sidewalk : TileType.grass;
  }

  TileType _mapRoadTileGidToType(int localId) {
    return localId == 5 ? TileType.sidewalk : TileType.asphalt;
  }

  TileType? _mapMarkingTileGidToType(int localId) {
    switch (localId) {
      case 32:
        return TileType.laneLineH;
      case 33:
        return TileType.laneLineV;
      case 34:
      case 36:
        return TileType.centerLineH;
      case 35:
        return TileType.centerLineV;
      case 40:
        return TileType.crosswalkH;
      case 41:
        return TileType.crosswalkV;
      case 42:
        return TileType.laneLineV;
      case 43:
        return TileType.laneLineH;
      default:
        return null;
    }
  }

  TileType _transposeTileType(TileType type) {
    switch (type) {
      case TileType.centerLineH:
        return TileType.centerLineV;
      case TileType.centerLineV:
        return TileType.centerLineH;
      case TileType.laneLineH:
        return TileType.laneLineV;
      case TileType.laneLineV:
        return TileType.laneLineH;
      case TileType.crosswalkH:
        return TileType.crosswalkV;
      case TileType.crosswalkV:
        return TileType.crosswalkH;
      default:
        return type;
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
      worldProps: worldProps,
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
      activeScenarioId: scenarioManager.currentQuest?.scenario.id,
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
      buildingSprites: _buildingSprites,
      npcManager: _npcManager,
      trafficManager: _trafficManager,
      scoringSystem: scoringSystem,
      scenarioManager: scenarioManager,
      signalTimer: _signalTimer,
      mapCols: mapCols,
      mapRows: mapRows,
      tileSize: tileSize,
      texTileSize: texTileSize,
      tiledTileSprites: _tiledTileSprites,
    );
  }
}
